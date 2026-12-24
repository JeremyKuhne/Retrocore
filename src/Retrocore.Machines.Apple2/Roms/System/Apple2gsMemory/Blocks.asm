; retrocore: style=strict
;; The functions for blocks and handles ($0507-$094D).

;; NewHandle: makes a block, and puts its handle in the caller's result, or 0. A block of 0 bytes is an empty one, whose
;; handle goes to the purge list.
;; The stack has the size, the owner, the attributes and the address, which counts only for a block that has a fixed
;; bank or address.
;; Out: A = 0 or the error, carry = set for an error
.proc MakeBlock
    jsl EnterVector

.if ROM_VERSION != 0
    ; The owner of the handles, when there is a new table of them.
    lda #$FFFF
    sta BlockOwner
.endif
    jsl TakeFreeHandleVector
    bcc NoRoom
    ldx #BlockSize + 2 - BlockAddress

    ;; The next word of the arguments, from the last. They are in the order of a handle.
    NextWord:
    lda CallArguments,x
    sta BlockAddress,x
    dex
    dex
    bpl NextWord
    lda BlockOwner
    beq BadOwner
    lda BlockSize
    ora BlockSize + 2
    beq MakeEmpty
    jsl FindRoomVector
    bcc NoRoom
    jsr LinkHandle
    bra GiveHandle

    ;; The owner is 0.
    BadOwner:
    lda #MEMORY_ERROR_OWNER
    bra Fail

    ;; There is no room, for the block or for more handles.
    NoRoom:
    lda #MEMORY_ERROR_NO_ROOM

    ;; The error. The handle is free again.
    Fail:
    sta CallError
    jsr AddToFreeList

    ; There is no handle.
    stz WorkHandle
    stz WorkHandle + 2

    ;; The handle goes to the caller, or 0.
    GiveHandle:
    lda WorkHandle
    sta CallArguments + 12
    lda WorkHandle + 2
    sta CallArguments + 14
.if ROM_VERSION = 3

    ; A write to the ROM changes nothing. It may have been for a logic analyzer.
    lda CallArguments + 12
    sta l:MadeHandleMark
    lda CallArguments + 14
    sta l:MadeHandleMark + 2
.endif
    jml LeaveVector

    ;; A block of 0 bytes.
    MakeEmpty:
    lda BlockAttributes
    bit #ATTRIBUTES_PLACED
    beq KeepEmpty
    lda #MEMORY_ERROR_LOCKED
    bra Fail

    ;; The handle goes to the purge list.
    KeepEmpty:
    jsr LinkHandle::StoreHandle
    jsr AddToPurgeList
    bra GiveHandle
.endproc

;; ReAllocHandle: makes a block for an empty handle, with the size, owner, attributes and address that the caller gives.
;; The stack has the arguments of <MakeBlock>, then the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc RemakeBlock
    jsl EnterVector
    jsr CheckArgument
    lda [WorkHandle]
    ldy #2
    ora [WorkHandle],y
    beq Remake
    lda #MEMORY_ERROR_NOT_EMPTY
    sta CallError
    jml LeaveVector

    ;; The handle is empty.
    Remake:
    jsr UnlinkHandle
    ldx #BlockSize + 2 - BlockAddress

    ;; The next word of the arguments, from the last.
    NextWord:
    lda CallArguments + 4,x
    sta BlockAddress,x
    dex
    dex
    bpl NextWord
    lda BlockOwner
    beq BadOwner
    lda BlockSize
    ora BlockSize + 2
    beq MakeEmpty
    jsl FindRoomVector
    bcc NoRoom
    jsr LinkHandle
    bra Return

    ;; The owner is 0.
    BadOwner:
    lda #MEMORY_ERROR_OWNER
    bra Fail

    ;; There is no room.
    NoRoom:
    lda #MEMORY_ERROR_NO_ROOM

    ;; The error.
    Fail:
    sta CallError

    ;; The handle stays empty.
    KeepEmpty:
    jsr AddToPurgeList

    ;; The end.
    Return:
    jml LeaveVector

    ;; A block of 0 bytes.
    MakeEmpty:
    lda BlockAttributes
    bit #ATTRIBUTES_PLACED
    beq StoreEmpty
    lda #MEMORY_ERROR_LOCKED
    bra Fail

    ;; The handle gets the attributes and the owner.
    StoreEmpty:
    jsr LinkHandle::StoreHandle
    bra KeepEmpty
.endproc

;; RestoreHandle: makes a block for an empty handle, with what the handle has.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc RestoreBlock
    jsl EnterVector
    jsr CheckArgument
    jsr LoadHandle
    lda BlockAddress
    ora BlockAddress + 2
    beq CheckAttributes
    lda #MEMORY_ERROR_NOT_EMPTY
    bra Fail

    ;; A block with a place of its own cannot come back.
    CheckAttributes:
    lda BlockAttributes
    bit #ATTRIBUTE_BANK | ATTRIBUTE_ADDRESS
    beq CheckSize
    lda #MEMORY_ERROR_ATTRIBUTES
    bra Fail

    ;; A block of 0 bytes needs no memory.
    CheckSize:
    lda BlockSize
    ora BlockSize + 2
    beq Return
    jsl AllocateBlockVector
    bcc Return
    lda #MEMORY_ERROR_NO_ROOM

    ;; The error.
    Fail:
    sta CallError

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; DisposeHandle: frees a block and its handle, whether it is locked or not.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc DiscardBlock
    jsl EnterVector
    jsr CheckArgument
.if ROM_VERSION = 3
    jsr LeavePlaces
.endif
    jsr UnlinkHandle
    jsr AddToFreeList
.if ROM_VERSION = 3
    lda WorkHandle
    sta l:DiscardedHandleMark
    lda WorkHandle + 2
    sta l:DiscardedHandleMark + 2
.endif
    jml LeaveVector
.endproc

;; DisposeAll: frees all the blocks and handles of an owner, those of the purge list too. ROM 03 does nothing when the
;; owner is that of the caller's own code.
;; The stack has the owner.
;; Out: A = 0 or the error, carry = set for an error
.proc DiscardOwned
    jsl EnterVector
.if ROM_VERSION = 3

    ; <FindCallersOwner> gives 0 for a caller without an owner, so owner 0 gives no error to such a caller.
    jsr FindCallersOwner
    cmp CallArguments
    bne DiscardOthers
    lda #0
    sta CallError
    bra Return

    ;; The owner is another.
    DiscardOthers:
.endif
    jsr PrepareOwner
    bcs Return
    jsr DiscardList
    lda a:PurgeList + 2
    tax
    lda a:PurgeList
    jsr DiscardList

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; Frees an owner's handles from a list, and their blocks.
;; In: A = the low word of the list's first handle, X = its high word
;; In: OwnerMask, BlockOwner = as <PrepareOwner> leaves them
.proc DiscardList
    ; The next one, before this one goes to another list.
    jsr FindOwned
    bcc Return
    pha
    phx
.if ROM_VERSION = 3
    jsr LeavePlaces
.endif
    jsr UnlinkHandle
    jsr AddToFreeList
    plx
    pla
    bra DiscardList

    ;; There are no more.
    Return:
    rts
.endproc

;; PurgeHandle: takes the memory from a block that can be purged. The handle stays, and is empty.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc PurgeBlock
    jsl EnterVector
    jsr CheckArgument
    jsr PurgeUnlocked
    jml LeaveVector
.endproc

;; PurgeAll: does that for all the blocks of an owner. It goes on after a block that it cannot purge, and gives the
;; error. In ROM 03 a 0 in bits 12-15 of the owner stands for all types, and owner 0 for all owners.
;; The stack has the owner.
;; Out: A = 0 or the error, carry = set for an error
.proc PurgeOwned
    jsl EnterVector
.if ROM_VERSION = 3
    jsr PrepareOwner::PrepareAnyOwner
.else
    jsr PrepareOwner
.endif
    bcs Return

    ;; The owner's next handle.
    NextHandle:
    jsr FindOwned
    bcc Return
    pha
    phx
    jsr PurgeUnlocked
    plx
    pla
    bra NextHandle

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; Moves a handle to the purge list, which frees its memory, when it is not locked and its purge level is not 0.
;; In: WorkHandle = the handle
;; Out: CallError = the error, when it stays
.proc PurgeUnlocked
    ldy #HandleAttributes
    lda [WorkHandle],y
    bmi Locked
    bit #ATTRIBUTE_PURGE_LEVEL
    beq NotPurgeable

    ; The memory is free when the handle is not in the used list.
.if ROM_VERSION = 3
    jsr LeavePlaces
.endif
    jsr UnlinkHandle
    jsr AddToPurgeList
    bra Return

    ;; It is locked.
    Locked:
    lda #MEMORY_ERROR_LOCKED
    bra Fail

    ;; Its purge level is 0.
    NotPurgeable:
    lda #MEMORY_ERROR_NOT_PURGEABLE

    ;; The error.
    Fail:
    sta CallError

    ;; The end.
    Return:
    rts
.endproc

;; GetHandleSize: puts a block's size in the caller's result.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc GetBlockSize
    jsl EnterVector
    jsr CheckArgument
    ldy #HandleSize
    lda [WorkHandle],y
    sta CallArguments + 4
    iny
    iny
    lda [WorkHandle],y
    sta CallArguments + 6
    jml LeaveVector
.endproc

;; SetHandleSize: changes a block's size. A block that gets larger stays where it is when there is room; otherwise it
;; moves, when it is not locked or fixed. One that must be in one bank can go up to the next bank in its gap even then.
;; A block that gets 0 bytes is empty.
;; The stack has the size, then the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc SetBlockSize
    jsl EnterVector
    jsr CheckArgument
    jsr LoadHandle
    lda BlockAddress
    ora BlockAddress + 2
    bne CompareSizes
    lda BlockSize
    ora BlockSize + 2
    bne NoBlock

    ;; Compares the two sizes. The old one changes places with the new one.
    CompareSizes:
    ldx BlockSize + 2
    lda CallArguments + 6
    stx CallArguments + 6
    sta BlockSize + 2
    ldx BlockSize
    lda CallArguments + 4
    stx CallArguments + 4
    sta BlockSize
    sec
    sbc CallArguments + 4
    tax
    lda BlockSize + 2
    sbc CallArguments + 6
    bne CheckChange
    txa
    beq Leave

    ;; The size changes.
    CheckChange:
    bcs Grow
    lda BlockSize
    ora BlockSize + 2
    bne StoreSize

    ; The new size is 0.
    lda BlockAttributes
    bit #ATTRIBUTES_PLACED
    bne Locked
.if ROM_VERSION = 3
    jsr LeavePlaces
.endif
    jsr UnlinkHandle
    jsr AddToPurgeList

    ;; The block stays where it is. The handle gets the size.
    StoreSize:
    ldy #HandleSize
    lda BlockSize
    sta [WorkHandle],y
    iny
    iny
    lda BlockSize + 2
    sta [WorkHandle],y

    ;; The end.
    Leave:
    jmp Return

    ;; The handle has no block.
    NoBlock:
    lda #MEMORY_ERROR_EMPTY
    bra Fail

    ;; It cannot move.
    Locked:
    lda #MEMORY_ERROR_LOCKED
    bra Fail

    ;; There is no room.
    NoRoom:
    lda #MEMORY_ERROR_NO_ROOM

    ;; The error.
    Fail:
    sta CallError
    jmp Return

    ;; The block gets larger.
    Grow:
    lda BlockAddress
    sta GapStart
    sta CallArguments
    lda BlockAddress + 2
    sta GapStart + 2
    sta CallArguments + 2
    ora BlockAddress
    beq FindPlace

    ; The gap that has the block now goes up to the next block. The block must stay at its start, if it can.
    ldy #0
    lda [UpperHandle],y
    sta GapEnd
    iny
    iny
    lda [UpperHandle],y
    sta GapEnd + 2
    lda BlockAttributes
    pha
    ora #ATTRIBUTE_FIXED
    sta BlockAttributes
    jsl FitInGapVector
    pla
    sta BlockAttributes
    bcc MustMove

    ; There is room.
    ldy #HandleSize
    lda BlockSize
    sta [WorkHandle],y
    iny
    iny
    lda BlockSize + 2
    sta [WorkHandle],y
    ldy #0
    lda GapStart
    sta [WorkHandle],y
    iny
    iny
    lda GapStart + 2
    sta [WorkHandle],y

    ; It starts where it did, or it moves up in the gap.
    cmp BlockAddress + 2
    bne MoveBlock
    lda GapStart
    cmp BlockAddress
    beq Leave
    bra MoveBlock

    ;; There is no room above it. A block that is locked or fixed cannot move.
    MustMove:
    bit BlockAttributes
    bmi Locked
    bvs Locked

    ;; Finds another place. After ROM 00 the purge level is 0 meanwhile, so that the block is not purged for it.
    FindPlace:
.if ROM_VERSION != 0
    ldy #HandleAttributes
    lda BlockAttributes
    and #(~ATTRIBUTE_PURGE_LEVEL) & $FFFF
    sta [WorkHandle],y
.endif
    jsl FindRoomVector
.if ROM_VERSION = 3

    ; The search can move the block. Its bytes are where the handle has them now.
    lda [WorkHandle]
    sta CallArguments
    ldy #2
    lda [WorkHandle],y
    sta CallArguments + 2
.endif
.if ROM_VERSION != 0
    ldy #HandleAttributes
    lda BlockAttributes
    sta [WorkHandle],y
.endif
.if ROM_VERSION = 3
    bcs UseRoom
    brl NoRoom

    ;; There is a place.
    UseRoom:
.else
    bcc NoRoom
.endif

    ; The handle above the place can be the block's own, which goes now.
    lda LowerHandle + 2
    pha
    lda LowerHandle
    pha
    jsr UnlinkHandle
    pla
    sta LowerHandle
    pla
    sta LowerHandle + 2
    ldy #HandleNext
    lda [LowerHandle],y
    sta UpperHandle
    iny
    iny
    lda [LowerHandle],y
    sta UpperHandle + 2
    jsr LinkHandle

    ;; Copies the bytes to the new place.
    MoveBlock:
    lda GapStart
    sta MoveTarget
    lda GapStart + 2
    sta MoveTarget + 2
    lda CallArguments
    sta MoveSource
    lda CallArguments + 2
    sta MoveSource + 2
    lda CallArguments + 4
    sta MoveSize
    lda CallArguments + 6
    sta MoveSize + 2
    jsl MoveBytesVector

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; FindHandle: puts the handle of the block that has an address in the caller's result, or 0.
;; The stack has the address.
;; Out: A = 0, carry = clear
.proc FindBlock
    jsl EnterVector
    stz CallArguments + 4
    stz CallArguments + 6
    jsr StartUpward

    ;; The next gap.
    NextGap:
    jsr GoUp
    beq Found
    lda CallArguments
    cmp GapStart
    lda CallArguments + 2
    sbc GapStart + 2
    bcc Found
    lda CallArguments
    cmp GapEnd
    lda CallArguments + 2
    sbc GapEnd + 2
    bcc Return
    bra NextGap

    ;; The address is in the block below the gap.
    Found:
    lda LowerHandle
    sta CallArguments + 4
    lda LowerHandle + 2
    sta CallArguments + 6

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; FreeMem: puts the count of free bytes in the caller's result: the gaps between the blocks.
;; Out: A = 0, carry = clear
.proc GetFreeMemory
    jsl EnterVector
    stz CallArguments
    stz CallArguments + 2
    jsr StartUpward

    ;; The next gap.
    NextGap:
    jsr GoUp
    beq Return
    sec
    lda GapEnd
    sbc GapStart
    tax
    lda GapEnd + 2
    sbc GapStart + 2
    tay
    clc
    txa
    adc CallArguments
    sta CallArguments
    tya
    adc CallArguments + 2
    sta CallArguments + 2
    bra NextGap

    ;; There are no more.
    Return:
    jml LeaveVector
.endproc

.if ROM_VERSION = 3
;; RealFreeMem: puts the count of bytes that are free, or that would be if all the blocks that can be purged were gone,
;; in the caller's result: 4 GB less the size of each block that stays. The markers have what is not RAM.
;; Out: A = 0, carry = clear
.proc GetAvailableMemory
    ; A page zero on the stack, with the handle.
    phd
    pha
    pha
    tsc
    tcd
    stz CountResult
    stz CountResult + 2
    lda l:UsedList
    tax
    lda l:UsedList + 2

    ;; The next handle: its high word is in A, and its low word in X.
    NextHandle:
    stx CountHandle
    sta CountHandle + 2

    ; A block with a purge level counts as free, unless it is locked.
    ldy #HandleAttributes
    lda [CountHandle],y
    and #ATTRIBUTE_PURGE_LEVEL
    beq AddSize
    lda [CountHandle],y
    bpl GetNext

    ;; The block stays: adds its size.
    AddSize:
    ldy #HandleSize
    lda [CountHandle],y
    clc
    adc CountResult
    sta CountResult
    iny
    iny
    lda [CountHandle],y
    adc CountResult + 2
    sta CountResult + 2

    ;; Gets the handle after it.
    GetNext:
    ldy #HandleNext
    lda [CountHandle],y
    tax
    iny
    iny
    lda [CountHandle],y
    bne NextHandle

    ; What the blocks leave of 4 GB.
    lda #0
    tax
    sec
    sbc CountResult
    sta CountResult
    txa
    sbc CountResult + 2
    sta CountResult + 2
    pla
    pla
    pld
    lda #0
    clc
    rtl
.endproc
.endif

;; MaxBlock: puts the size of the largest gap in the caller's result.
;; Out: A = 0, carry = clear
.proc GetLargestGap
    jsl EnterVector
    stz CallArguments
    stz CallArguments + 2
    jsr StartUpward

    ;; The next gap.
    NextGap:
    jsr GoUp
    beq Return
    sec
    lda GapEnd
    sbc GapStart
    tax
    lda GapEnd + 2
    sbc GapStart + 2
    tay
    cpx CallArguments
    sbc CallArguments + 2
    bcc NextGap
    stx CallArguments
    sty CallArguments + 2
    bra NextGap

    ;; There are no more.
    Return:
    jml LeaveVector
.endproc

;; TotalMem: puts the size of all the memory in the caller's result, with banks $E0 and $E1.
;; Out: A = 0, carry = clear
.proc GetTotalMemory
    jsl EnterVector
    stz CallArguments
    lda a:TopBank
    inc a
    inc a
    sta CallArguments + 2
    jml LeaveVector
.endproc

;; CheckHandle: gives an error for a handle that is not valid.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc CheckHandle
    jsl EnterVector
    jsr CheckArgument
    jml LeaveVector
.endproc

;; CompactMem: moves the blocks together, but not while an interrupt is being handled.
;; Out: A = 0, carry = clear
.proc CompactMemory
    ; The Memory Manager compacts nothing while <InterruptDepth> is not 0.
    jsl EnterVector
    lda a:InterruptDepth
    and #$00FF
    bne Return
.if ROM_VERSION != 0
    stz BlockAttributes
.endif
    jsl CompactRegionVector

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; HLock: locks a block: it is not moved or purged.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc LockBlock
    jsl EnterVector
    jsr CheckArgument
    ldy #HandleAttributes
    lda [WorkHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [WorkHandle],y
    jml LeaveVector
.endproc

;; HLockAll: locks all the blocks of an owner.
;; The stack has the owner.
;; Out: A = 0 or the error, carry = set for an error
.proc LockOwned
    jsl EnterVector
    jsr PrepareOwner
    bcs Return

    ;; The owner's next handle.
    NextHandle:
    jsr FindOwned
    bcc Return
    pha
    ldy #HandleAttributes
    lda [WorkHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [WorkHandle],y
    pla
    bra NextHandle

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; Makes the mask for the functions that take all the blocks of an owner. A 0 in bits 0-7 or in bits 8-11 of the owner
;; stands for all values. Bits 12-15 cannot be 0.
;; In: CallArguments = the owner
;; Out: BlockOwner = the owner, OwnerMask = the mask
;; Out: A = the low word of <UsedList>, X = its high word
;; Out: carry = set for an owner that is not valid, with <CallError>
.proc PrepareOwner
    lda CallArguments
    bit #OWNER_TYPE
    beq BadOwner
    sta BlockOwner

    ; Bits 12-15 always count.
    ora #OWNER_TYPE
.if ROM_VERSION = 3

    ;; Bits 8-11.
    CheckAuxiliary:
.endif
    bit #OWNER_AUXILIARY
    beq CheckNumber
    ora #OWNER_AUXILIARY

    ;; Bits 0-7.
    CheckNumber:
    bit #OWNER_NUMBER
    beq StoreMask
    ora #OWNER_NUMBER

    ;; The mask is ready.
    StoreMask:
    sta OwnerMask
    lda a:UsedList + 2
    tax
    lda a:UsedList
    clc
    rts

    ;; Bits 12-15 are 0.
    BadOwner:
    lda #MEMORY_ERROR_OWNER
    sta CallError
    sec
    rts
.if ROM_VERSION = 3

    ;; Takes any owner. The bits that are 0 in 12-15 do not count, so type $3 stands for types $7, $B and $F too.
    PrepareAnyOwner:
    lda CallArguments
    sta BlockOwner
    bra CheckAuxiliary
.endif
.endproc

;; HUnlock: unlocks a block.
;; The stack has the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc UnlockBlock
    jsl EnterVector
    jsr CheckArgument
    ldy #HandleAttributes
    lda [WorkHandle],y
    and #(~ATTRIBUTE_LOCKED) & $FFFF
    sta [WorkHandle],y
    jml LeaveVector
.endproc

;; HUnlockAll: unlocks all the blocks of an owner.
;; The stack has the owner.
;; Out: A = 0 or the error, carry = set for an error
.proc UnlockOwned
    jsl EnterVector
    jsr PrepareOwner
    bcs Return

    ;; The owner's next handle.
    NextHandle:
    jsr FindOwned
    bcc Return
    pha
    ldy #HandleAttributes
    lda [WorkHandle],y
    and #(~ATTRIBUTE_LOCKED) & $FFFF
    sta [WorkHandle],y
    pla
    bra NextHandle

    ;; The end.
    Return:
    jml LeaveVector
.endproc

;; SetPurge: sets a block's purge level.
;; The stack has the level, then the handle.
;; Out: A = 0 or the error, carry = set for an error
.proc SetPurgeLevel
    jsl EnterVector
    jsr CheckArgument
    lda CallArguments + 4
    and #>ATTRIBUTE_PURGE_LEVEL
    xba
    sta CallArguments + 4
    ldy #HandleAttributes
    lda [WorkHandle],y
    and #(~ATTRIBUTE_PURGE_LEVEL) & $FFFF
    ora CallArguments + 4
    sta [WorkHandle],y
    jml LeaveVector
.endproc

;; SetPurgeAll: sets the purge level of all the blocks of an owner.
;; The stack has the level, then the owner.
;; Out: A = 0 or the error, carry = set for an error
.proc SetOwnedPurgeLevel
    jsl EnterVector
    lda CallArguments + 2
    and #>ATTRIBUTE_PURGE_LEVEL
    xba
    sta CallArguments + 2
    jsr PrepareOwner
    bcs Return

    ;; The owner's next handle.
    NextHandle:
    jsr FindOwned
    bcc Return
    pha
    ldy #HandleAttributes
    lda [WorkHandle],y
    and #(~ATTRIBUTE_PURGE_LEVEL) & $FFFF
    ora CallArguments + 2
    sta [WorkHandle],y
    pla
    bra NextHandle

    ;; The end.
    Return:
    jml LeaveVector
.endproc
