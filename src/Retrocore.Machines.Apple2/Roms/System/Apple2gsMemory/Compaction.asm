; retrocore: style=strict
;; The routine that moves blocks, compaction and purging ($0EEA-$11A3).

;; Copies bytes, also between banks and to a place that overlaps. It makes the block move instruction on the stack, with
;; an RTL after it, and runs it for a part of the bytes at a time, which stays in one bank at each side.
;; In: MoveSource, MoveTarget, MoveSize = what to copy
;; Out: MoveSize = no meaning
.proc MoveBytes
    lda MoveSize
    bne Move
    dec MoveSize + 2
    bpl Move
    rtl

    ;; There is something to move.
    Move:
    ; From here on the size is one less.
    dec MoveSize
    ldx MoveSource
    cpx MoveTarget
    lda MoveSource + 2
    sbc MoveTarget + 2
    bcs MoveFromStart

    ; The target is above the source: copies from the last byte. X and Y have the addresses of the last bytes.
    txa
    adc MoveSize
    tax
    lda MoveSource + 2
    adc MoveSize + 2

.if ROM_VERSION != 0
    ; The instruction and the RTL after it, in memory: the opcode, the target's bank, the source's, the RTL.
    and #$00FF
.endif
    ora #RTL_OPCODE << 8
    pha
    lda MoveSize
    sta MoveCount
    adc MoveTarget
    tay
    lda MoveSize + 2
    adc MoveTarget + 2
    xba
    ora #MVP_OPCODE
    pha
    bra CopyPartDown

    ;; The next part, below: the banks change when the last byte copied was the first of its bank.
    NextBankOfEnd:
    sta MoveSize + 2
    lda 2,s
    cpx #$FFFF
    bne CheckTargetEnd
    sbc #$0100

    ;; The target's bank.
    CheckTargetEnd:
    cpy #$FFFF
    bne StoreBanks
    dec a

    ;; The banks of the instruction.
    StoreBanks:
    sta 2,s

    ;; Copies a part, at most up to the start of one of the banks. <MoveCount> has the bytes less one.
    CopyPartDown:
    cpx MoveCount
    bcs LimitTarget
    stx MoveCount

    ;; The target's bytes from its bank's start.
    LimitTarget:
    cpy MoveCount
    bcs RunMoveDown
    sty MoveCount

    ;; The instruction runs from the stack, and its RTL comes back to <PartDone>.
    RunMoveDown:
    lda #(FIRMWARE_BANK + PartDone - 1) >> 8
    pha
    lda #<(PartDone - 1) << 8
    pha

    ; The address of the instruction, less one, in bank 0.
    tsc
    clc
    adc #4
    pha
    lda MoveCount
    rtl

    ;; What is left to copy, less one.
    PartDone:
    lda MoveSize
    clc
    sbc MoveCount
    sta MoveSize
    sta MoveCount
    lda MoveSize + 2
    sbc #0
    bpl NextBankOfEnd

    ; The instruction goes, and the data bank that it changed comes back.
    pla
    pla
    pea .bankbyte(MEMORY_BANK) << 8 | .bankbyte(MEMORY_BANK)
    plb
    plb
    rtl

    ;; The target is not above the source: copies from the first byte.
    MoveFromStart:
    ldy MoveTarget
    lda MoveSource + 2
.if ROM_VERSION != 0
    and #$00FF
.endif
    ora #RTL_OPCODE << 8
    pha
    lda MoveTarget + 2
    xba
    ora #MVN_OPCODE
    pha
    lda MoveSize
    sta MoveCount
    bra CopyPartUp

    ;; The next part, above: the banks change when the last byte copied was the last of its bank.
    NextBankOfStart:
    sta MoveSize + 2
    lda 2,s
    cpx #1
    bcs CheckTargetStart
    adc #$0100

    ;; The target's bank.
    CheckTargetStart:
    cpy #0
    bne StoreBanksUp
    inc a

    ;; The banks of the instruction.
    StoreBanksUp:
    sta 2,s

    ;; Copies a part, at most up to the end of one of the banks.
    CopyPartUp:
    txa
    eor #$FFFF
    cmp MoveCount
    bcs LimitTargetUp
    sta MoveCount

    ;; The target's bytes to its bank's end.
    LimitTargetUp:
    tya
    eor #$FFFF
    cmp MoveCount
    bcs RunMoveUp
    sta MoveCount

    ;; The instruction runs from the stack, and its RTL comes back to <PartDoneUp>.
    RunMoveUp:
    lda #(FIRMWARE_BANK + PartDoneUp - 1) >> 8
    pha
    lda #<(PartDoneUp - 1) << 8
    pha

    ; The address of the instruction, less one, in bank 0.
    tsc
    clc
    adc #4
    pha
    lda MoveCount
    rtl

    ;; What is left to copy, less one.
    PartDoneUp:
    lda MoveSize
    clc
    sbc MoveCount
    sta MoveSize
    sta MoveCount
    lda MoveSize + 2
    sbc #0
    bpl NextBankOfStart

    ; The instruction goes, and the data bank that it changed comes back.
    pla
    pla
    pea .bankbyte(MEMORY_BANK) << 8 | .bankbyte(MEMORY_BANK)
    plb
    plb
    rtl
.endproc

.if ROM_VERSION = 3
;; Makes room, a step at a time: asks the routines that can free memory, compacts, purges from level 3 down to 1 until
;; there is enough, asks the routines again, and purges all that can go.
;; In: PurgePass = 0 the first time
;; In: BlockAttributes, BlockAddress, BlockSize = as for <FindRoom>
;; Out: carry = set when it is worth another look, clear when there is no more to do. It is always set after the last
;;   step, so <FindRoom> does not end when the routines gave enough at step 6 and there is still no place
.proc MakeRoom
    clc

    ; While <InterruptDepth> is not 0, nothing moves and nothing goes.
    lda a:InterruptDepth
    and #$00FF
    bne Return
    inc PurgePass
    lda PurgePass

    ; This leaves the carry set.
    cmp #(StepsEnd - Steps) / 2
    bcs Return
    asl a
    tax
    jmp (Steps, x)

    ;; The routine of each step.
    Steps:
    .word 0, AskFirst, Compact, PurgeLevel, PurgeLevel, PurgeLevel, AskAgain

    ;; The end of <Steps>.
    StepsEnd:

    ;; Step 1: asks the routines first.
    AskFirst:
    jsr ForgetPlaces
    jsl NoRoomVector
    bcc CompactNext
    rtl

    ;; They have not enough: goes on with step 2.
    CompactNext:
    inc PurgePass
    lda PurgePass

    ;; Step 2: compacts, and there is reason to look again.
    Compact:
    jsl CompactRegionVector
    sec
    rtl

    ;; Steps 3-5: purges.
    PurgeLevel:
    jsl PurgeRegionVector
    bcs Compact

    ;; Step 6: asks the routines again. When they have enough, all blocks that can be purged go too.
    AskAgain:
    jsl NoRoomVector
    bcc Return
    pea 0
    ldx #TOOL_PURGE_ALL
    jsl ToolDispatcher
    bra Compact

    ;; The end.
    Return:
    rtl
.endproc
.else
;; Makes room, a step at a time: first compacts, and then purges, from level 3 down to 1 until there is enough, and
;; compacts. In ROM 00 nothing is purged.
;; In: PurgePass = 0 the first time
;; In: BlockAttributes, BlockAddress, BlockSize = as for <FindRoom>
;; Out: carry = set when it is worth another look, clear when there is no more to do
.proc MakeRoom
    clc

    ; While <InterruptDepth> is not 0, nothing moves and nothing goes.
    lda a:InterruptDepth
    and #$00FF
    bne Return

    ; The first step only compacts.
    inc PurgePass
    lda PurgePass
    cmp #1
    beq Compact
    jsl PurgeRegionVector
    bcs Compact

    ; A routine of the system's can free something of its own. When it does, it leaves in A the pass that <PurgeRegion>
    ; gets.
    lda PurgePass
    jsl NoRoomVector
    bcc Return
    jsl PurgeRegionVector

    ;; Compacts, and there is reason to look again.
    Compact:
    jsl CompactRegionVector
    sec

    ;; The end.
    Return:
    rtl
.endproc
.endif

;; Moves the blocks below a marker up, each as far as the one above it lets it. A locked or a fixed one stays.
;; In: BlockAttributes, BlockAddress = as for `ChooseRegion`, after ROM 00, which goes through all the banks
;; Keeps: D
.proc CompactRegion
.if ROM_VERSION != 0
    jsr ChooseRegion
.endif

    ; A page zero of its own.
    phd
    tsc
    sec
    sbc #PAGE_BYTES
    tcs
    tcd
.if ROM_VERSION = 0

    ; From bank $E1 down, through all the banks.
    ldx #LastMarker - UsedList
.endif
    jsr StartDownward

    ;; The next block down.
    NextBlock:
    ; The block becomes the upper one.
    lda LowerHandle
    sta UpperHandle
    lda LowerHandle + 2
    sta UpperHandle + 2
    ldy #HandlePrevious + 2
    lda [UpperHandle],y
    sta LowerHandle + 2
    dey
    dey
    lda [UpperHandle],y
    sta LowerHandle
    ora LowerHandle + 2
    beq Return
    dey
    dey

    ;; The next word of the handle, from its size back to its owner and attributes.
    NextWord:
    lda [LowerHandle],y
    tyx
    sta BlockAddress,x
    dey
    dey
    cpy #HandleAttributes
    bcs NextWord

    ; A locked or a fixed one stays.
    bit #ATTRIBUTE_LOCKED | ATTRIBUTE_FIXED
    bne NextBlock

    ;; The next word of the block's address and of the one above it.
    NextOfAddresses:
    tyx
    lda [LowerHandle],y
    sta BlockAddress,x

    ; The gap is from the block's own start to the block above it.
    sta GapStart,x
    lda [UpperHandle],y
    sta GapEnd,x
    dey
    dey
    bpl NextOfAddresses
    jsl FitInGapVector

    ; It stays when it is at the end already.
    lda GapStart
    cmp BlockAddress
    bne MoveUp
    lda GapStart + 2
    cmp BlockAddress + 2
    beq NextBlock

    ;; Moves the block to the end of the gap.
    MoveUp:
    lda GapStart
    sta [LowerHandle]
    sta MoveTarget
    ldy #2
    lda GapStart + 2
    sta [LowerHandle],y
    sta MoveTarget + 2
    jsl MoveBytesVector
    bra NextBlock

    ;; There are no more.
    Return:
    tsc
    clc
    adc #PAGE_BYTES
    tcs
    pld
    rtl
.endproc

.if ROM_VERSION = 3
;; What <NoRoomVector> goes to: asks each routine of the queue <RoomRoutines> to free memory.
;; In: PurgePass = the pass: 1 the first time, and otherwise the memory was purged
;; In: BlockSize = the bytes
;; Out: carry = set when the routines say that they freed as much, clear otherwise
;; Keeps: D
.proc AskRoomRoutines
    lda a:RoomRoutines + 2
    tax
    ora a:RoomRoutines
    bne MakePage
    clc
    rtl

    ;; Makes a page zero on the stack, with what <RoomStage> and the names after it have.
    MakePage:
    pha
    pha
    phx
    lda a:RoomRoutines
    pha
    pei (BlockSize + 2)
    pei (BlockSize)
    pei (PurgePass)
    phd
    tsc
    tcd
    stz RoomFreed
    stz RoomFreed + 2

    ; The stage for the routines: 0 for pass 1, and 1 otherwise.
    ldx #0
    lda RoomStage
    cmp #1
    beq StoreStage
    ldx #1

    ;; The stage is in X.
    StoreStage:
    stx RoomStage

    ;; The next routine. It takes the arguments from the stack, and leaves the bytes that it freed.
    NextRoutine:
    pha
    pha
    pei (RoomNeeded + 2)
    pei (RoomNeeded)
    pei (RoomStage)
    jsl FIRMWARE_BANK + CallRoomRoutine
    pla
    clc
    adc RoomFreed
    sta RoomFreed
    pla
    adc RoomFreed + 2
    sta RoomFreed + 2
    lda [RoomHeader]
    tax
    ldy #2
    lda [RoomHeader],y
    sta RoomHeader + 2
    stx RoomHeader
    ora RoomHeader
    bne NextRoutine

    ; Whether it is enough.
    lda RoomNeeded + 2
    cmp RoomFreed + 2
    bcc Enough
    bne TooLittle
    lda RoomFreed
    cmp RoomNeeded
    bcs Enough

    ;; It is not.
    TooLittle:
    clc
    bra DropPage

    ;; It is.
    Enough:
    sec

    ;; Takes the page from the stack.
    DropPage:
    pld
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    rtl
.endproc

;; Goes to a routine of the queue, by an RTL to the first byte after its header. A header without its signature stops
;; the machine.
;; In: RoomHeader = the header
.proc CallRoomRoutine
    ldy #RoomHeaderSignature
    lda [RoomHeader],y
    cmp #ROOM_SIGNATURE
    bne Broken
    lda RoomHeader
    clc
    adc #ROOM_HEADER_BYTES

    ; The address less one: the bank first, and then its low word over the two bytes below it.
    pei (RoomHeader + 1)
    phb
    dec a
    sta 1,s
    rtl

    ;; The queue is damaged.
    Broken:
    pea MEMORY_ERROR_QUEUE
    pea 0
    pea 0
    ldx #TOOL_SYSTEM_FAILURE
    jsl ToolDispatcher
.endproc

;; AddToOOMQueue: puts a routine that can free memory at the start of the queue.
;; The stack has the address of its header.
;; Out: A = 0 or the Miscellaneous Tools' error, carry = set for an error
.proc AddRoomRoutine
    jsl EnterVector
    pei (CallArguments + 2)
    pei (CallArguments)
    pea .bankbyte(RoomRoutines)
    pea RoomRoutines & $FFFF
    ldx #TOOL_ADD_TO_QUEUE
    jsl ToolDispatcher
    sta CallError
    jml LeaveVector
.endproc

;; RemoveFromOOMQueue: takes a routine out of the queue.
;; The stack has the address of its header.
;; Out: A = 0 or the Miscellaneous Tools' error, carry = set for an error
.proc RemoveRoomRoutine
    jsl EnterVector
    pei (CallArguments + 2)
    pei (CallArguments)
    pea .bankbyte(RoomRoutines)
    pea RoomRoutines & $FFFF
    ldx #TOOL_DELETE_FROM_QUEUE
    jsl ToolDispatcher
    sta CallError
    jml LeaveVector
.endproc
.elseif ROM_VERSION = 1
;; What <NoRoomVector> goes to: frees nothing.
;; Out: carry = clear
.proc GiveUp
    clc
    rtl
.endproc
.endif

.if ROM_VERSION = 0
;; Purges nothing: ROM 00 does not purge blocks to make room.
;; Out: carry = clear
.proc PurgeRegion
    clc
    rtl
.endproc

;; What <NoRoomVector> goes to: frees nothing.
;; Out: carry = clear
.proc GiveUp
    clc
    rtl
.endproc
.else

;; Purges the blocks below a marker, from the top, until those have more bytes than the new block, with one more counted
;; for each. A block with purge level 3 goes with all the others of that level that its owner has.
;; In: PurgePass = the pass, from <FIRST_PURGE_PASS> for level 3 to two more for level 1
;; In: A = the pass too, which only ROM 01 looks at
;; In: BlockSize = the bytes
;; In: BlockAttributes, BlockAddress = as for <ChooseRegion>
;; Out: carry = set when that was enough or there was no more to purge, clear for <PURGE_PASSES> and more
;; Out: PurgePass = one less than the pass of the next step. The next step is the pass that this stopped in when there
;;   was enough, and <PURGE_PASSES> when there is no more to purge
.proc PurgeRegion
.if ROM_VERSION = 3
    lda PurgePass
.endif
    cmp #PURGE_PASSES
    bcc Start
    clc
    rtl

    ;; There is a purge level for the pass.
    Start:
    ; <BytesNeeded> goes below 0 when there is enough.
    ldx BlockSize
    stx BytesNeeded
    ldx BlockSize + 2
    stx BytesNeeded + 2

    ;; Starts from the marker.
    StartPass:
    rep #%00010000
    jsr ChooseRegion
    sep #%00010000
    .i8
    lda a:UsedList,x
    sta ScanHandle
    lda a:UsedList + 2,x
    sta ScanHandle + 2

    ; The marker's neighbour below.
    ldy #HandlePrevious + 2
    lda [ScanHandle],y
    sta LowerHandle + 2
    ldy #HandlePrevious
    lda [ScanHandle],y
    sta LowerHandle

    ;; The next block that can be purged.
    NextBlock:
    jsr FindPurgeable
    bcc NextLevel
    jsr PurgeScanned

    ; Level 3.
    lda PurgePass
    cmp #FIRST_PURGE_PASS
    beq PurgeOwner

    ; Goes on from the handle above it.
    lda UpperHandle
    sta ScanHandle
    lda UpperHandle + 2
    sta ScanHandle + 2
    lda BytesNeeded + 2
    bpl NextBlock
    bra Finish

    ;; Purge level 3: the others of that level with the same owner go too. Bits 8-11 of the owner do not count.
    PurgeOwner:
    ldy #HandleOwner
    lda [ScanHandle],y
    and #(~OWNER_AUXILIARY) & $FFFF
    pha

    ;; Goes on from the handle above the one that went.
    NextOfOwner:
    lda UpperHandle
    sta ScanHandle
    lda UpperHandle + 2
    sta ScanHandle + 2

    ;; The next block that can be purged, until one is the owner's.
    FindOfOwner:
    jsr FindPurgeable
    bcc OwnerDone
    ldy #HandleOwner
    lda [ScanHandle],y
    and #(~OWNER_AUXILIARY) & $FFFF
    cmp 1,s
    bne FindOfOwner
    jsr PurgeScanned
    bra NextOfOwner

    ;; The owner has no more. It goes on when the low word of what is needed is below $8000, whatever the high word is.
    OwnerDone:
    pla
    lda BytesNeeded
    bpl StartPass

    ;; That is all. The next step adds 1 to the pass.
    Finish:
    dec PurgePass
    rep #%00010000
    .i16
    sec
    rtl

    ;; There are no more of this level. The next pass has the level below it.
    NextLevel:
    inc PurgePass
    lda PurgePass
    cmp #PURGE_PASSES
    bcc StartPass
    bra Finish
.endproc

;; Finds the next block down that can be purged in this pass.
;; In: ScanHandle = the handle to go on from, LowerHandle = the one below it, X, Y = 8 bits wide
;; Out: carry = set when there is one, with its handle in <ScanHandle> and its neighbours in <LowerHandle> and
;;   <UpperHandle>
.proc FindPurgeable
    .i8
    ; The pass's purge level, in the place of the attributes'.
    ldx PurgePass
    lda FIRMWARE_BANK + PurgeLevels - FIRST_PURGE_PASS - 1,x
    and #$FF00
    pha

    ;; The next handle down.
    NextHandle:
    lda ScanHandle
    sta UpperHandle
    lda ScanHandle + 2
    sta UpperHandle + 2
    lda LowerHandle
    sta ScanHandle
    lda LowerHandle + 2
    sta ScanHandle + 2
    ldy #HandlePrevious + 2
    lda [ScanHandle],y
    sta LowerHandle + 2
    ldy #HandlePrevious
    lda [ScanHandle],y
    sta LowerHandle
    ora LowerHandle + 2
    beq None

    ; A block that cannot have the screens' memory gets nothing from banks 0 and 1.
    lda BlockAttributes
    bit #ATTRIBUTE_NO_SPECIAL
    beq CheckLevel
    ldy #2
    lda [ScanHandle],y
    lsr a
    beq None

    ;; A locked one stays, and one with a lower purge level than the pass's.
    CheckLevel:
    ldy #HandleAttributes
    lda [ScanHandle],y
    bmi NextHandle
    and #ATTRIBUTE_PURGE_LEVEL
    cmp 1,s
    bcc NextHandle
    sec
    pla
    rts

    ;; There are no more.
    None:
    clc
    pla
    rts
.endproc
.i16

;; The purge levels of <PurgeRegion>'s passes, from <FIRST_PURGE_PASS>.
PurgeLevels:
    .byte 3, 2, 1

;; Moves the handle that <FindPurgeable> found to the purge list, and counts its bytes.
;;
;; When the purge list is empty, it writes to $00000C-$00000F: it sets the previous handle of a first one that is not
;; there.
;; In: ScanHandle = the handle
;; In: LowerHandle, UpperHandle = its neighbours
;; In: X, Y = 8 bits wide
;; Out: BytesNeeded = less the block's size and 1
.proc PurgeScanned
    .i8
    ; The one below it leads to the one above, and it leads to the old first one of the purge list.
    phb
    ldy #HandleNext
    lda UpperHandle
    sta [LowerHandle],y
    lda a:PurgeList
    pha
    sta [ScanHandle],y
    ldy #HandleNext + 2
    lda UpperHandle + 2
    sta [LowerHandle],y
    lda a:PurgeList + 2
    sta [ScanHandle],y
    tay
    phy

    ; The one below it is the previous one of the one above.
    ldy #HandlePrevious + 2
    lda LowerHandle + 2
    sta [UpperHandle],y
    ldy #HandlePrevious
    lda LowerHandle
    sta [UpperHandle],y

    ; It has none before it, and no block.
    lda #0
    sta [ScanHandle],y
    ldy #HandlePrevious + 2
    sta [ScanHandle],y
    ldy #2
    sta [ScanHandle],y
    sta [ScanHandle]

    ; The purge list starts with it.
    lda ScanHandle + 2
    sta a:PurgeList + 2
    lda ScanHandle
    sta a:PurgeList

    ; The old first one gets it as its previous one, by the address and the data bank on the stack.
    plb
    ldy #HandlePrevious
    sta (1,s),y
    lda ScanHandle + 2
    ldy #HandlePrevious + 2
    sta (1,s),y
    pla
    plb

    ; The carry is clear, so one more goes.
    ldy #HandleSize
    lda BytesNeeded
    clc
    sbc [ScanHandle],y
    sta BytesNeeded
    ldy #HandleSize + 2
    lda BytesNeeded + 2
    sbc [ScanHandle],y
    sta BytesNeeded + 2
    rts
.endproc
.endif
.i16

.if ROM_VERSION = 3
;; Moves the places of the last searches when they are at a handle that leaves the used list: <LastFixedPlace> to the
;; handle before it, and <LastMovablePlace>, where the next search from above starts, to the handle after it.
;; In: WorkHandle = the handle
.proc LeavePlaces
    lda WorkHandle + 2
    beq Return
    cmp a:LastFixedPlace + 2
    bne CheckMovable
    lda WorkHandle
    cmp a:LastFixedPlace
    bne CheckMovable
    ldy #HandlePrevious
    lda [WorkHandle],y
    sta a:LastFixedPlace
    ldy #HandlePrevious + 2
    lda [WorkHandle],y
    sta a:LastFixedPlace + 2
    bra Return

    ;; The other place.
    CheckMovable:
    lda WorkHandle
    cmp a:LastMovablePlace
    bne Return
    lda WorkHandle + 2
    cmp a:LastMovablePlace + 2
    bne Return
    ldy #HandleNext
    lda [WorkHandle],y
    sta a:LastMovablePlace
    ldy #HandleNext + 2
    lda [WorkHandle],y
    sta a:LastMovablePlace + 2

    ;; The end.
    Return:
    rts
.endproc

;; Forgets those places: the next search from above looks at all the gaps.
.proc ForgetPlaces
    lda #0
    sta l:LastFixedPlace
    sta l:LastFixedPlace + 2
    sta l:LastMovablePlace
    sta l:LastMovablePlace + 2
    rts
.endproc
.endif
