; retrocore: style=strict
;; The lists of handles ($0C2E-$0EE9).

;; Finds an owner's next handle in a list.
;; In: A = the low word of the first handle to look at, X = its high word
;; In: OwnerMask, BlockOwner = as <PrepareOwner> leaves them
;; Out: carry = set when there is one, with WorkHandle = the handle, A = the low word of the one after it, X = its high
;;   word
.proc FindOwned
    clc

    ;; The next handle. The carry is clear until one is found.
    NextHandle:
    sta WorkHandle
    stx WorkHandle + 2
    ora WorkHandle + 2
    beq Return
    ldy #HandleOwner
    lda [WorkHandle],y
    and OwnerMask
    cmp BlockOwner
    beq GetNext
    clc

    ;; Gets the handle after it.
    GetNext:
    ldy #HandleNext + 2
    lda [WorkHandle],y
    tax
    dey
    dey
    lda [WorkHandle],y
    bcc NextHandle

    ;; The end of the list or the owner's handle.
    Return:
    rts
.endproc

;; Puts a handle with its block in the used list.
;; In: WorkHandle = the handle
;; In: LowerHandle, UpperHandle = its neighbours
;; In: GapStart = the block's address
;; In: BlockAttributes, BlockOwner, BlockSize = what the handle gets
;; Out: BlockAddress = the block's address
;; Entry:
;;   StoreHandle = copies the page's copy of a handle, from <BlockAddress> on, to the handle
.proc LinkHandle
    ldy #HandleNext
    lda WorkHandle
    sta [LowerHandle],y
    iny
    iny
    lda WorkHandle + 2
    sta [LowerHandle],y
    ldy #HandlePrevious
    lda WorkHandle
    sta [UpperHandle],y
    iny
    iny
    lda WorkHandle + 2
    sta [UpperHandle],y

    ; The address goes to the handle with the rest.
    lda GapStart
    sta BlockAddress
    lda GapStart + 2
    sta BlockAddress + 2

    ;; Copies the page's copy to the handle.
    StoreHandle:
    ldy #HANDLE_BYTES - 2

    ;; The next word, from the last.
    NextWord:
    tyx
    lda BlockAddress,x
    sta [WorkHandle],y
    dey
    dey
    bpl NextWord
    rts
.endproc

;; Copies a handle to the page, from <BlockAddress> on.
;; In: WorkHandle = the handle
.proc LoadHandle
    ldy #HANDLE_BYTES - 2

    ;; The next word, from the last.
    NextWord:
    tyx
    lda [WorkHandle],y
    sta BlockAddress,x
    dey
    dey
    bpl NextWord
    rts
.endproc

;; Finds a place for the block of an empty handle, with what the handle has.
;; In: WorkHandle = the handle
;; Out: carry = clear when it has its block, set when there is no room, or when it had a block
.proc AllocateBlock
    jsr LoadHandle
    lda BlockAddress
    ora BlockAddress + 2
    bne Return
    jsr UnlinkHandle
    jsl FindRoomVector
    bcc StayEmpty
    jsr LinkHandle
    clc
    rtl

    ;; There is no room: the handle is empty again.
    StayEmpty:
    jsr AddToPurgeList

    ;; The end.
    Return:
    sec
    rtl
.endproc

;; Takes a handle from its list.
;; In: WorkHandle = the handle
;; Out: LowerHandle, UpperHandle = its neighbours
.proc UnlinkHandle
    ldy #HandlePrevious
    lda [WorkHandle],y
    sta LowerHandle
    iny
    iny
    lda [WorkHandle],y
    sta LowerHandle + 2
    ldy #HandleNext
    lda [WorkHandle],y
    sta UpperHandle
    iny
    iny
    lda [WorkHandle],y
    sta UpperHandle + 2
    lda UpperHandle
    ora UpperHandle + 2
    beq CheckLower
    ldy #HandlePrevious
    lda LowerHandle
    sta [UpperHandle],y
    iny
    iny
    lda LowerHandle + 2
    sta [UpperHandle],y

    ;; The handle before it.
    CheckLower:
    lda LowerHandle
    ora LowerHandle + 2
    beq CheckFirst
    ldy #HandleNext
    lda UpperHandle
    sta [LowerHandle],y
    iny
    iny
    lda UpperHandle + 2
    sta [LowerHandle],y
    rts

    ;; It has none: a list may start with it.
    CheckFirst:
    ldx #FreeList - UsedList
    lda WorkHandle
    cmp a:FreeList
    bne CheckPurge
    lda WorkHandle + 2
    cmp a:FreeList + 2
    beq StoreFirst

    ;; The purge list.
    CheckPurge:
    lda WorkHandle
    cmp a:PurgeList
    bne Return
    lda WorkHandle + 2
    cmp a:PurgeList + 2
    bne Return
    ldx #PurgeList - UsedList

    ;; The list starts with the one after it.
    StoreFirst:
    lda UpperHandle
    sta a:UsedList,x
    lda UpperHandle + 2
    sta a:UsedList + 2,x

    ;; The end.
    Return:
    rts
.endproc

;; Takes a handle from the free list. When it is empty, makes a table of 50 handles.
;; Out: carry = set when there is one, with WorkHandle = the handle
.proc TakeFreeHandle
    lda a:FreeList
    sta WorkHandle
    lda a:FreeList + 2
    sta WorkHandle + 2
    ora WorkHandle
    bne Take
    lda #NEW_HANDLES
    jsl MakeHandleTableVector
    bcc Return
    jsr AddToFreeListAfterTable
    bra TakeFreeHandle

    ;; The first one of the list.
    Take:
    ldy #HandleNext
    lda [WorkHandle],y
    sta LowerHandle
    sta a:FreeList
    iny
    iny
    lda [WorkHandle],y
    sta a:FreeList + 2
    sta LowerHandle + 2
    ora LowerHandle
    beq Found

    ; The next one is the first now.
    lda #0
    ldy #HandlePrevious
    sta [LowerHandle],y
    iny
    iny
    sta [LowerHandle],y

    ;; There is one.
    Found:
    sec

    ;; The end, with the carry.
    Return:
    rtl
.endproc

;; Puts a handle at the start of the free list, without a block.
;; In: WorkHandle = the handle, or 0 for none
;; Entry:
;;   AddToList = puts a chain of handles at the start of a list: X has the list, as an offset from <UsedList>, and Y the
;;     size of the chain
.proc AddToFreeList
    ldy #HANDLE_BYTES
    ldx #FreeList - UsedList

    ;; Puts a chain at the start of a list.
    AddToList:
    lda WorkHandle + 2
    beq Return

    ; The last handle of the chain leads to the old first one.
    phy
    dey
    dey
    lda a:UsedList + 2,x
    sta [WorkHandle],y
    sta UpperHandle + 2
    dey
    dey
    lda a:UsedList,x
    sta [WorkHandle],y
    sta UpperHandle

    ; The list starts with the chain.
    lda WorkHandle
    sta a:UsedList,x
    lda WorkHandle + 2
    sta a:UsedList + 2,x

    ; The first has none before it, and no block.
    lda #0
    ldy #HandlePrevious + 2
    sta [WorkHandle],y
    dey
    dey
    sta [WorkHandle],y
    ldy #0
    sta [WorkHandle],y
    iny
    iny
    sta [WorkHandle],y

    ; The old first one gets the chain's last as its previous one.
    pla
    ldy UpperHandle + 2
    beq Return
    ldy #HandlePrevious
    sec
    sbc #HANDLE_BYTES
    clc
    adc WorkHandle
    sta [UpperHandle],y
    iny
    iny
    lda WorkHandle + 2
    adc #0
    sta [UpperHandle],y

    ;; The end.
    Return:
    rts
.endproc

;; Puts the handles of a new table in the free list, but for its first, which is the table's own.
;; In: WorkHandle = the table, Y = its size
;; Out: WorkHandle = the first handle after its own
;; Entry:
;;   AddRest = puts them in the list of X
.proc AddToFreeListAfterTable
    ldx #FreeList - UsedList

    ;; The first handle is the table's own.
    AddRest:
    tya
    sec
    sbc #HANDLE_BYTES
    tay
    lda WorkHandle
    clc
    adc #HANDLE_BYTES
    sta WorkHandle
    lda WorkHandle + 2
    adc #0
    sta WorkHandle + 2
    jmp AddToFreeList::AddToList
.endproc

;; Puts the handles of a new table in the purge list, but for its first.
;; In: WorkHandle = the table, Y = its size
;; Out: WorkHandle = the first handle after its own
.proc AddToPurgeListAfterTable
    ldx #PurgeList - UsedList
    bra AddToFreeListAfterTable::AddRest
.endproc

;; Puts a handle at the start of the purge list, without a block.
;; In: WorkHandle = the handle
.proc AddToPurgeList
    ldy #HANDLE_BYTES
    ldx #PurgeList - UsedList
    bra AddToFreeList::AddToList
.endproc

;; Goes to the next gap up the used list.
;; In: UpperHandle = the handle below it
;; Out: LowerHandle = that handle, UpperHandle = the one above it
;; Out: GapStart, GapEnd = the gap between their blocks
;; Out: zero = set when there is none above it, and the gap is as before
.proc GoUp
    sep #%00010000
    .i8
    lda UpperHandle
    sta LowerHandle
    lda UpperHandle + 2
    sta LowerHandle + 2
    ldy #HandleNext
    lda [LowerHandle],y
    sta UpperHandle
    ldy #HandleNext + 2
    lda [LowerHandle],y
    sta UpperHandle + 2
    beq GoDown::Return
    bra GoDown::GetGap
.endproc
.i16

;; Goes to the next gap down the used list.
;; In: LowerHandle = the handle above it
;; Out: UpperHandle = that handle, LowerHandle = the one below it
;; Out: GapStart, GapEnd = the gap between their blocks
;; Out: zero = set when there is none below it, and the gap is as before
;; Entry:
;;   GetGap = gets the gap between the two, with X and Y 8 bits wide
;;   Return = returns with Z, and X and Y 16 bits wide
.proc GoDown
    sep #%00010000
    .i8
    lda LowerHandle
    sta UpperHandle
    lda LowerHandle + 2
    sta UpperHandle + 2
    ldy #HandlePrevious
    lda [UpperHandle],y
    sta LowerHandle
    ldy #HandlePrevious + 2
    lda [UpperHandle],y
    sta LowerHandle + 2
    beq Return

    ;; The gap is from the end of the lower block to the start of the upper one.
    GetGap:
    ldy #HandleSize
    clc
    lda [LowerHandle],y
    adc [LowerHandle]
    sta GapStart
    ldy #HandleSize + 2
    lda [LowerHandle],y
    ldy #2
    adc [LowerHandle],y
    sta GapStart + 2
    lda [UpperHandle],y
    sta GapEnd + 2
    lda [UpperHandle]
    sta GapEnd
    iny

    ;; The end, with Z.
    Return:
    rep #%00010000
    .i16
    rts
.endproc

.if ROM_VERSION = 3
;; Goes up the used list to the next gap that is not empty: what <GoUp> does, but for blocks that touch.
;; In: UpperHandle = the handle below it
;; Out: LowerHandle, UpperHandle = the handles before and after the gap
;; Out: GapStart, GapEnd = the gap between their blocks
;; Out: zero = set when there is no such gap
;; Entry:
;;   Found = returns with the zero flag clear, and X and Y 16 bits wide
;;   Return = returns with the flag as it is
.proc GoUpToGap
    ;; The next gap up.
    NextGap:
    sep #%00010000
    .i8
    lda UpperHandle
    sta LowerHandle
    lda UpperHandle + 2
    sta LowerHandle + 2
    ldy #HandleNext
    lda [LowerHandle],y
    sta UpperHandle
    ldy #HandleNext + 2
    lda [LowerHandle],y
    sta UpperHandle + 2
    beq Return
    ldy #HandleSize
    clc
    lda [LowerHandle],y
    adc [LowerHandle]
    sta GapStart
    ldy #HandleSize + 2
    lda [LowerHandle],y
    ldy #2
    adc [LowerHandle],y
    sta GapStart + 2
    lda [UpperHandle],y
    sta GapEnd + 2
    lda [UpperHandle]
    sta GapEnd
    cmp GapStart
    bne Found
    lda GapStart + 2
    cmp GapEnd + 2
    bne Found
    bra NextGap

    ;; The gap has some bytes.
    Found:
    iny

    ;; The end, with Z.
    Return:
    rep #%00010000
    .i16
    rts
.endproc

;; Goes down the used list to the next gap that is not empty: what <GoDown> does, but for blocks that touch.
;; In: LowerHandle = the handle above it
;; Out: LowerHandle, UpperHandle = the handles before and after the gap
;; Out: GapStart, GapEnd = the gap between their blocks
;; Out: zero = set when there is no such gap
.proc GoDownToGap
    ;; The next gap down.
    NextGap:
    sep #%00010000
    .i8
    lda LowerHandle
    sta UpperHandle
    lda LowerHandle + 2
    sta UpperHandle + 2
    ldy #HandlePrevious
    lda [UpperHandle],y
    sta LowerHandle
    ldy #HandlePrevious + 2
    lda [UpperHandle],y
    sta LowerHandle + 2
    beq GoUpToGap::Return
    ldy #HandleSize
    clc
    lda [LowerHandle],y
    adc [LowerHandle]
    sta GapStart
    ldy #HandleSize + 2
    lda [LowerHandle],y
    ldy #2
    adc [LowerHandle],y
    sta GapStart + 2
    lda [UpperHandle],y
    sta GapEnd + 2
    lda [UpperHandle]
    sta GapEnd
    cmp GapStart
    bne GoUpToGap::Found
    lda GapStart + 2
    cmp GapEnd + 2
    bne GoUpToGap::Found
    bra NextGap
.endproc
.i16
.endif

;; Makes a block with new handles, each linked to the one before and the one after it. The first is the block's own.
;; In: A = the count of handles, BlockOwner = their owner
;; Out: carry = set when there is room, with WorkHandle = the table, Y = its size
;; Out: BlockAddress, BlockAttributes, BlockSize = 0
.proc MakeHandleTable
    ; One more for the table's own block, and 20 bytes for each.
    inc a
    asl a
    asl a
    sta BlockSize
    asl a
    asl a
    adc BlockSize
    sta BlockSize
    stz BlockSize + 2

    ; The table cannot move.
    lda #ATTRIBUTE_LOCKED | ATTRIBUTE_FIXED | ATTRIBUTE_TABLE | ATTRIBUTE_NO_SPECIAL
    sta BlockAttributes
    jsl FindRoomVector
    bcc Return
    lda GapStart
    sta WorkHandle
    lda GapStart + 2
    sta WorkHandle + 2
    jsr LinkHandle

.if ROM_VERSION = 0
    ; The block has the owner that its handles have, without the auxiliary number.
    lda BlockOwner
    and #~OWNER_AUXILIARY & $FFFF
.else
    ; The block is the Memory Manager's. Its other handles have the one in <BlockOwner>.
    lda #OWNER_NONE
.endif
    ldy #HandleOwner
    sta [WorkHandle],y

    ; The size.
    lda BlockSize
    sta GapStart
    stz BlockAddress
    stz BlockAddress + 2
    stz BlockAttributes
    stz BlockSize
    stz BlockSize + 2
    ldy #HANDLE_BYTES

    ;; The next handle: the one before it and the one after it.
    NextHandle:
    tya
    sec
    sbc #HANDLE_BYTES
    clc
    adc WorkHandle
    sta LowerHandle
    lda WorkHandle + 2
    adc #0
    sta LowerHandle + 2
    tya
    clc
    adc #HANDLE_BYTES
    clc
    adc WorkHandle
    sta UpperHandle
    lda WorkHandle + 2
    adc #0
    sta UpperHandle + 2
    ldx #0

    ;; The next word of the handle.
    NextWord:
    lda BlockAddress,x
    sta [WorkHandle],y
    iny
    iny
    inx
    inx
    cpx #HANDLE_BYTES
    bcc NextWord
    cpy GapStart
    bcc NextHandle

    ;; The end.
    Return:
    rtl
.endproc

;; Takes a function's handle, and leaves the function with an error when it is not valid: when the handle before it does
;; not lead to it, and it is not the first of a list.
;; In: CallArguments = the handle
;; Out: WorkHandle = the handle
;; Entry:
;;   CheckWorkHandle = looks at <WorkHandle>, whose high word is in A, with Z from it
.proc CheckArgument
    lda CallArguments
    sta WorkHandle
    lda CallArguments + 2
    sta WorkHandle + 2

    ;; Looks at a handle. The first 64 KB have none.
    CheckWorkHandle:
    beq BadHandle
    ldy #HandlePrevious
    lda [WorkHandle],y
    sta LowerHandle
    iny
    iny
    lda [WorkHandle],y
    sta LowerHandle + 2
    ora LowerHandle
    beq CheckFirsts

    ; The one before it must lead to it.
    ldy #HandleNext
    lda [LowerHandle],y
    cmp WorkHandle
    bne BadHandle
    iny
    iny
    lda [LowerHandle],y
    cmp WorkHandle + 2
    bne BadHandle

    ;; It is valid.
    Return:
    rts

    ;; It has none before it: it must be the first of a list.
    CheckFirsts:
    ldx #FreeList - UsedList

    ;; The next list, from the last.
    NextList:
    lda WorkHandle
    cmp UsedList,x
    bne GoToNextList
    lda WorkHandle + 2
    cmp UsedList + 2,x
    beq Return

    ;; The list before it.
    GoToNextList:
    dex
    dex
    dex
    dex
    bpl NextList

    ;; It is not valid. The function that called ends here.
    BadHandle:
    lda #MEMORY_ERROR_HANDLE
    sta CallError
    pla
    jml LeaveVector
.endproc
