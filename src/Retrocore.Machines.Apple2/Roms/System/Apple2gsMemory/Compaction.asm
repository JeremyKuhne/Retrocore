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

    ; The instruction and the RTL after it, in memory: the opcode, the target's bank, the source's, the RTL.
    and #$00FF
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
    and #$00FF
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

;; Makes room, a step at a time: first compacts, and then purges, from level 3 down to 1 until there is enough, and
;; compacts.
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

;; Moves the blocks below a marker up, each as far as the one above it lets it. A locked or a fixed one stays.
;; In: BlockAttributes, BlockAddress = as for <ChooseRegion>
;; Keeps: D
.proc CompactRegion
    jsr ChooseRegion

    ; A page zero of its own.
    phd
    tsc
    sec
    sbc #PAGE_BYTES
    tcs
    tcd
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

;; What <NoRoomVector> goes to: frees nothing.
;; Out: carry = clear
.proc GiveUp
    clc
    rtl
.endproc

;; Purges the blocks below a marker, from the top, until those have more bytes than the new block, with one more counted
;; for each. A block with purge level 3 goes with all the others of that level that its owner has.
;; In: A, PurgePass = the pass: 2 for level 3, 3 for level 2 and 4 for level 1
;; In: BlockSize = the bytes
;; In: BlockAttributes, BlockAddress = as for <ChooseRegion>
;; Out: carry = set when that was enough or there was no more to purge, clear for pass 5 and more
;; Out: PurgePass = the pass of the next step, less one. That is the pass that it stopped in when there was enough, and
;;   <PURGE_PASSES> when there is no more to purge
.proc PurgeRegion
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
    cmp #2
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
    lda FIRMWARE_BANK + PurgeLevels - 3,x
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

;; The purge levels of <PurgeRegion>'s passes, from pass 2.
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
.i16
