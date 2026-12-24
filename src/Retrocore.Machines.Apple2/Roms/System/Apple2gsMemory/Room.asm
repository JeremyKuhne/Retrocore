; retrocore: style=strict
;; The search for a place for a block ($0A38-$0C2D).

.if ROM_VERSION = 3
; The walks of <FindRoom>.

;; The walk up.
StepUp = GoUpToGap

;; The walk down.
StepDown = GoDownToGap
.else
; The walks of <FindRoom>.

;; The walk up.
StepUp = GoUp

;; The walk down.
StepDown = GoDown
.endif

;; Finds a place for a block, and makes room by <MakeRoomVector> when there is none.
;;
;; A block that cannot move goes as low as it can, and one that can move as high as it can. Both go to bank 1 and up
;; first, then to banks $E0 and $E1, and last to bank 0, unless the attributes give the bank. A table of handles goes to
;; banks $E0 and $E1 first. In ROM 03 the search for one that can move first goes on below `LastMovablePlace`, and
;; leaves out the gaps above that.
;; In: BlockAddress, BlockAttributes, BlockSize = what the block needs
;; Out: carry = set when there is a place, with its address in <GapStart>, and the handles before and after it in
;;   <LowerHandle> and <UpperHandle>
;; Out: BlockAttributes = with <ATTRIBUTE_FIXED> and <ATTRIBUTE_BANK> for a fixed address
.proc FindRoom
.if ROM_VERSION = 3
    inc a:SearchCount
    bne CheckAddress
    inc a:SearchCount + 2

    ;; Whether the block has a fixed address.
    CheckAddress:
.endif
    lda BlockAttributes
    bit #ATTRIBUTE_ADDRESS
    beq CheckFixed

    ; The fixed address gives the bank, too.
    ora #ATTRIBUTE_FIXED | ATTRIBUTE_BANK
    sta BlockAttributes

    ;; Whether the block can move.
    CheckFixed:
    bit #ATTRIBUTE_FIXED
.if ROM_VERSION = 3
    bne Unmovable
    jmp GoOnFromLast

    ;; It cannot.
    Unmovable:
.else
    beq Movable
.endif
    bit #ATTRIBUTE_TABLE
    beq ChooseStart
    ldx #TopMarker - UsedList
    jsr StartUpward::From

    ;; The next gap of banks $E0 and $E1.
    NextSlowGap:
    jsr StepUp
    beq NotInSlow
    jsl FitInGapVector
    bcc NextSlowGap
    rtl

    ;; There is no place there: a table goes where others do.
    NotInSlow:
    lda BlockAttributes

    ;; Where a block that cannot move starts.
    ChooseStart:
    ldx #Bank0Marker - UsedList
    bit #ATTRIBUTE_BANK
    beq StartWalk

    ; Bank 0 has a walk of its own.
    lda BlockAddress + 2
    beq TryBank0

    ; Banks $E0 and $E1 start after the marker of the banks without RAM.
    cmp #$E0
    bcc StartWalk
    ldx #TopMarker - UsedList

    ;; Goes up from the marker of X.
    StartWalk:
    jsr StartUpward::From

    ;; The next gap up.
    NextGapUp:
    jsr StepUp
    beq TryBank0
    jsl FitInGapVector
    bcc NextGapUp
.if ROM_VERSION = 3

    ; The place counts as the last one, unless the block had to be there.
    lda BlockAttributes
    bit #ATTRIBUTE_BANK
    bne ReturnPlace
    bit #ATTRIBUTE_ADDRESS
    bne ReturnPlace
    lda WorkHandle
    sta a:LastFixedPlace
    lda WorkHandle + 2
    sta a:LastFixedPlace + 2

    ;; There is a place.
    ReturnPlace:
.endif
    rtl

    ;; Bank 0, from its start.
    TryBank0:
    jsr StartUpward

    ;; The next gap of bank 0.
    NextGapInBank0:
    jsr StepUp
    lda GapStart + 2
    bne MakeRoomBelow
    jsl FitInGapVector
    bcc NextGapInBank0
    rtl

    ;; There is no place. When there may be room now, it looks again.
    MakeRoomBelow:
    jsl MakeRoomVector
    bcc ReturnNone
    jmp FindRoom

    ;; There is no room.
    ReturnNone:
    rtl

    ;; A block that can move.
    Movable:
    bit #ATTRIBUTE_BANK
    beq TryFastBanks
    lda BlockAddress + 2
    beq TryLowBank
    cmp #$E0
    bcs TrySlowBanks

    ;; The banks below <TopBank>, down to bank 1.
    TryFastBanks:
    ldx #TopMarker - UsedList
    jsr StartDownward

    ;; The next gap down.
    NextFastGap:
    jsr StepDown
    lda GapStart + 2
    beq TrySlowBanks
    jsl FitInGapVector
    bcc NextFastGap
.if ROM_VERSION = 3

    ; The next search can go on from here.
    lda BlockAttributes
    bit #ATTRIBUTE_BANK
    bne ReturnPlaceAbove
    bit #ATTRIBUTE_ADDRESS
    bne ReturnPlaceAbove
    lda WorkHandle
    sta a:LastMovablePlace
    lda WorkHandle + 2
    sta a:LastMovablePlace + 2

    ;; There is a place.
    ReturnPlaceAbove:
.endif
    rtl

    ;; Banks $E1 and $E0.
    TrySlowBanks:
    ldx #LastMarker - UsedList
    jsr StartDownward

    ;; The next gap down.
    NextSlowGapDown:
    jsr StepDown
    lda GapStart + 2
    cmp #$E0
    bcc TryLowBank
    jsl FitInGapVector
    bcc NextSlowGapDown
    rtl

    ;; Bank 0.
    TryLowBank:
    ldx #Bank0Marker - UsedList
    jsr StartDownward

    ;; The next gap down.
    NextLowGap:
    jsr StepDown
    beq MakeRoomAbove
    jsl FitInGapVector
    bcc NextLowGap
    rtl

    ;; There is no place. When there may be room now, it looks again.
    MakeRoomAbove:
    jsl MakeRoomVector
    bcc ReturnNoneAbove
    jmp FindRoom

    ;; There is no room.
    ReturnNoneAbove:
    rtl
.if ROM_VERSION = 3

    ;; A block that can move: the gaps below the last one that got a place come first, down to bank 1.
    GoOnFromLast:
    bit #ATTRIBUTE_BANK
    bne SearchAll
    lda a:LastMovablePlace + 2
    beq SearchAll
    sta LowerHandle + 2
    lda a:LastMovablePlace
    sta LowerHandle

    ;; The next gap down.
    NextGapBelowLast:
    jsr StepDown
    lda GapStart + 2
    beq SearchAll
    jsl FitInGapVector
    bcc NextGapBelowLast
    lda BlockAttributes
    bit #ATTRIBUTE_ADDRESS
    bne CountQuickSearch
    lda WorkHandle
    sta a:LastMovablePlace
    lda WorkHandle + 2
    sta a:LastMovablePlace + 2

    ;; Counts it.
    CountQuickSearch:
    inc a:QuickSearchCount
    bne ReturnQuickly
    inc a:QuickSearchCount + 2

    ;; There is a place.
    ReturnQuickly:
    rtl

    ;; There is none there: looks at all the gaps.
    SearchAll:
    lda BlockAttributes
    jmp Movable
.endif
.endproc

;; Starts a walk up the used list, for <GoUp>.
;; Out: UpperHandle = the first handle
;; Entry:
;;   From = starts from the handle that has the offset X from <UsedList>
.proc StartUpward
    ldx #0

    ;; From the handle at X.
    From:
    lda a:UsedList,x
    sta UpperHandle
    lda a:UsedList + 2,x
    sta UpperHandle + 2
    rts
.endproc

;; Starts a walk down the used list, for <StepDown> or a walk of the caller's own.
;; In: X = the offset of the last handle, from <UsedList>
;; Out: LowerHandle = the handle
.proc StartDownward
    lda a:UsedList,x
    sta LowerHandle
    lda a:UsedList + 2,x
    sta LowerHandle + 2
    rts
.endproc

.if ROM_VERSION != 0
;; Gives the marker below which to compact or to purge for a block.
;; In: BlockAttributes, BlockAddress = as for <FindRoom>
;; Out: X = the offset of the marker from <UsedList>: <Bank0Marker> or <Bank1Marker> for a block that must be in bank 0
;;   or 1, and <LastMarker> for all others
.proc ChooseRegion
    ldx #LastMarker - UsedList
    lda BlockAttributes
    bit #ATTRIBUTE_BANK
    beq Return
    lda BlockAddress + 2
    beq Bank0
    lsr a
    bne Return
    ldx #Bank1Marker - UsedList

    ;; X has the marker.
    Return:
    rts

    ;; Bank 0 is the block's bank.
    Bank0:
    ldx #Bank0Marker - UsedList
    rts
.endproc
.endif

;; Looks whether a block fits in the gap between two others, by its attributes.
;; In: GapStart, GapEnd = the gap
;; In: BlockAddress, BlockAttributes, BlockSize = what the block needs
;; Out: carry = set when it does, with GapStart = the place: at the gap's start for a block that cannot move, and
;;   otherwise at its end
.proc FitInGap
.if ROM_VERSION = 3
    ; Most blocks have no limits: one that can move, and one that cannot. The lock and the purge level do not count.
    lda BlockAttributes
    and #(~(ATTRIBUTE_LOCKED | ATTRIBUTE_PURGE_LEVEL)) & $FFFF
    bne CheckOnlyFixed
    brl TakeEnd

    ;; Whether it only cannot move.
    CheckOnlyFixed:
    cmp #ATTRIBUTE_FIXED
    bne CheckBank
    brl CheckLength
.else
    ; There is no gap when the two blocks touch.
    lda GapStart
    cmp GapEnd
    bne CheckBank
    lda GapStart + 2
    cmp GapEnd + 2
    bne CheckBank

    ;; It does not fit.
    NoFit:
    clc
    rtl
.endif

    ;; A fixed bank: the gap must have a part of it. The place is not below the bank's start.
    CheckBank:
    lda BlockAttributes
    lsr a
    bcc CheckAddress
    tay
    lda GapEnd + 2
    cmp BlockAddress + 2
    bcc NoFitEither
    lda BlockAddress + 2
    cmp GapStart + 2
    bcc NoFitEither
    beq BankFits

    ; The bank after the gap's start.
    sta GapStart + 2
    stz GapStart

    ;; The bank is in the gap.
    BankFits:
    tya

    ;; A fixed address: the gap must have it.
    CheckAddress:
    lsr a
    bcc CheckPage
    tay
    lda GapEnd
    cmp BlockAddress
    lda GapEnd + 2
    sbc BlockAddress + 2
    bcc NoFit
    lda BlockAddress
    cmp GapStart
    bcc NoFit
    sta GapStart
    tya

    ;; A block that starts at a page: the place goes up to the next one. A block that can move has that done from the
    ;; gap's end.
    CheckPage:
    lsr a
    bit BlockAttributes
    bvc CheckSpecial
    bcc CheckSpecial
    tay
    lda #$00FF
    trb GapStart
    beq PageFits
    inc GapStart + 1
    lda GapEnd + 1
    cmp GapStart + 1

    ;; It does not fit.
    NoFitEither:
    bcc NoFit

    ;; The place is at a page's start.
    PageFits:
    tya

    ;; A block that cannot have the memory that the screens use: banks 0 and 1, bank $E0 below $6000, and bank $E1 below
    ;; $A000.
    CheckSpecial:
    lsr a
    bcc CheckCrossing
    ldy GapEnd + 2
    cpy #2
    bcc NoFit

    ; Bank $E0's last byte, and then bank $E1's.
    ldx #$5FFF
    cpy #$E0
    bcc CheckCrossing
    beq CheckScreen
    ldx #$9FFF

    ;; The screens' last byte is in X.
    CheckScreen:
    cpx GapStart
    bcc CheckCrossing
    cpx GapEnd
    bcs NoFit
    inx
    stx GapStart

    ;; A block that must be in one bank.
    CheckCrossing:
    lsr a
    bit BlockAttributes
    bvc FromEnd
    bcc CheckLength

    ;; Looks at each bank of the gap, from its first.
    NextBankUp:
    lda GapEnd + 2
    cmp GapStart + 2
    beq CheckLength
    pha
    lda GapEnd
    pha

    ; The end of the bank.
    stz GapEnd
    lda GapStart + 2
    inc a
    sta GapEnd + 2
    jsl FIRMWARE_BANK + CheckLength
    bcs DropEnd
    lda GapEnd
    sta GapStart
    lda GapEnd + 2
    sta GapStart + 2
    pla
    sta GapEnd
    pla
    sta GapEnd + 2
    bra NextBankUp

    ;; It fits. The rest of the gap does not count.
    DropEnd:
    pla
    pla
    rtl
.if ROM_VERSION = 3

    ;; It does not fit.
    NoFit:
    clc
    rtl
.endif

    ;; Whether the gap is as long as the block.
    CheckLength:
    sec
    lda GapEnd
    sbc GapStart
    tay
    lda GapEnd + 2
    sbc GapStart + 2
    cpy BlockSize
    sbc BlockSize + 2
    rtl

    ;; A block that can move goes to the gap's end.
    FromEnd:
    bcc TakeEnd
    lda GapStart + 2
    cmp GapEnd + 2
    beq TakeEnd
    pha
    lda GapStart
    pha
    stz GapStart
    lda GapEnd + 2

    ;; Looks at each bank of the gap, from its last.
    NextBankDown:
    sta GapStart + 2
    jsl FIRMWARE_BANK + TakeEnd
    bcs DropEnd
    lda GapStart
    sta GapEnd
    lda GapStart + 2
    sta GapEnd + 2
    dec a
    cmp 3,s
    bne NextBankDown
    pla
    sta GapStart
    pla
    sta GapStart + 2

    ;; The place is as many bytes before the gap's end as the block has, or at the start of that page.
    TakeEnd:
    sec
    lda GapEnd
    sbc BlockSize
    tax
    lda BlockAttributes
    and #ATTRIBUTE_PAGE
    beq CompareStart
    txa
    and #$FF00
    tax

    ;; The place cannot be below the gap's start.
    CompareStart:
    lda GapEnd + 2
    sbc BlockSize + 2
    bcc Return
    tay
    cpx GapStart
    sbc GapStart + 2
    bcc Return
    stx GapStart
    sty GapStart + 2

    ;; The end, with the carry.
    Return:
    rtl
.endproc
