; retrocore: style=strict
;; The routine for a line of a transfer of pixels ($3809-$38DD).

;; Sets the first of <QuickDrawVectors> for the mode, the direction and the shift of a transfer, through
;; <ChoosePixelSlabVector>.
.proc ChoosePixelSlab
    lda TransferMode
    and #$7F
    asl a
    asl a
    tax
    lda PixelShift
    beq Straight
    bit Backward
    bpl ShiftedForward
    lda l:FIRMWARE_BANK + PixelSlabJumps + 16,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 18,x
    bra SetHigh

    ;; From the first word to the last.
    ShiftedForward:
    lda l:FIRMWARE_BANK + PixelSlabJumps,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 2,x

    ;; Sets the second word of the jump.
    SetHigh:
    sta DrawSlabVector + 2
    rtl

    ;; There is no shift.
    Straight:
    lda TransferMode

    ; The fast ones need the mode copy, a clip that is a rectangle, at least three words, and the screen as source and
    ; image.
    bne NotFast
    lda RegionsClip
    bne NotFast
    lda TargetSpan
    cmp #4
    bcc NotFast
    lda SourceImage + 1
    cmp PortImage + 1
    bne NotFast
.if ROM_VERSION = 3
    and #$FFF
    cmp #(Screen >> 8) & $FFF
.else
    cmp #Screen >> 8
.endif
    bne NotFast
    sec
    bra HaveSpeed

    ;; One of the routines for all cases.
    NotFast:
    clc

    ;; The carry is set for the fast ones.
    HaveSpeed:
    bit Backward
    bpl Forward
    bcc SlowBackward
    lda l:FIRMWARE_BANK + PixelSlabJumps + 64
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 66
    bra SetHigh

    ;; From the last word to the first.
    SlowBackward:
    lda l:FIRMWARE_BANK + PixelSlabJumps + 48,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 50,x
    bra SetHigh

    ;; From the first word to the last.
    Forward:
    bcc SlowForward
    lda l:FIRMWARE_BANK + PixelSlabJumps + 68
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 70
    bra SetHigh

    ;; One of the routines for all cases.
    SlowForward:
    lda l:FIRMWARE_BANK + PixelSlabJumps + 32,x
    sta DrawSlabVector
    lda l:FIRMWARE_BANK + PixelSlabJumps + 34,x
    bra SetHigh
.endproc

;; The jumps of <ChoosePixelSlab>: four modes each shifted forward, shifted backward, straight forward and straight
;; backward, and then the two fast ones.
PixelSlabJumps:
    jml FIRMWARE_BANK + CopyShiftedForward
    jml FIRMWARE_BANK + OrShiftedForward
    jml FIRMWARE_BANK + ExclusiveOrShiftedForward
    jml FIRMWARE_BANK + BitClearShiftedForward
    jml FIRMWARE_BANK + CopyShiftedBackward
    jml FIRMWARE_BANK + OrShiftedBackward
    jml FIRMWARE_BANK + ExclusiveOrShiftedBackward
    jml FIRMWARE_BANK + BitClearShiftedBackward
    jml FIRMWARE_BANK + CopyStraightForward
    jml FIRMWARE_BANK + OrStraightForward
    jml FIRMWARE_BANK + ExclusiveOrStraightForward
    jml FIRMWARE_BANK + BitClearStraightForward
    jml FIRMWARE_BANK + CopyStraightBackward
    jml FIRMWARE_BANK + OrStraightBackward
    jml FIRMWARE_BANK + ExclusiveOrStraightBackward
    jml FIRMWARE_BANK + BitClearStraightBackward
    jml FIRMWARE_BANK + CopyFastBackward
    jml FIRMWARE_BANK + CopyFastForward
