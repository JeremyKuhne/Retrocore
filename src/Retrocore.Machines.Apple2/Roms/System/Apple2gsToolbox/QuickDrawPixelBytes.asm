; retrocore: style=strict
;; The words and the shift of a transfer of pixels ($3738-$3808). ROM 00 has them before the calls, and the later ROMs
;; after them.

;; Finds the first and last words of a line in the source and in the image, and the shift between them, through
;; <FindPixelBytesVector>.
;; Out: PixelShift = twice the bits to shift the source to the right
.proc FindPixelBytes
    bit SourceScb - 1
    bmi Wide
    lda SourceLeft
    sec
    sbc SourceBoundsLeft
    sta PixelShift
    lsr a
    and #$FFFE
    sta FirstSource
    lda SourceRight
    dec a
    sec
    sbc SourceBoundsLeft
    lsr a
    and #$FFFE
    sta LastSource
    lda PortLeft
    sec
    sbc BoundsLeft
    tax
    lsr a
    and #$FFFE
    sta FirstTarget
    lda PortRight
    dec a
    sec
    sbc BoundsLeft
    lsr a
    and #$FFFE
    sta LastTarget
    lda PixelShift
    and #3
    sta PixelShift
    txa
    and #3
    cmp PixelShift
    bcs HavePlace

    ; The image's pixel is to the left of the source's: starts a word earlier.
    dec FirstTarget
    dec FirstTarget
    clc
    adc #4

    ;; The pixels to shift, times four.
    HavePlace:
    sec
    sbc PixelShift
    asl a
    asl a
    bra SetShift

    ;; A pixel has two bits.
    Wide:
    lda SourceLeft
    sec
    sbc SourceBoundsLeft
    sta PixelShift
    lsr a
    lsr a
    and #$FFFE
    sta FirstSource
    lda SourceRight
    dec a
    sec
    sbc SourceBoundsLeft
    lsr a
    lsr a
    and #$FFFE
    sta LastSource
    lda PortLeft
    sec
    sbc BoundsLeft
    tax
    lsr a
    lsr a
    and #$FFFE
    sta FirstTarget
    lda PortRight
    dec a
    sec
    sbc BoundsLeft
    lsr a
    lsr a
    and #$FFFE
    sta LastTarget
    lda PixelShift
    and #7
    sta PixelShift
    txa
    and #7
    cmp PixelShift
    bcs HaveWidePlace
    dec FirstTarget
    dec FirstTarget
    clc
    adc #8

    ;; The pixels to shift, times two.
    HaveWidePlace:
    sec
    sbc PixelShift
    asl a

    ;; Twice the bits.
    SetShift:
    asl a
    sta PixelShift
    lda LastTarget
    sec
    sbc FirstTarget
    sta TargetSpan
    lda LastSource
    sec
    sbc FirstSource
    sta SourceSpan
    cmp TargetSpan
    beq Done
    bcc SourceShorter

    ; The source has a word more: the image starts a word earlier.
    lda #0
    sta FirstBits
    dec FirstTarget
    dec FirstTarget
    inc TargetSpan
    inc TargetSpan
    rtl

    ;; The source has a word less: takes one more.
    SourceShorter:
    inc LastSource
    inc LastSource
    inc SourceSpan
    inc SourceSpan

    ;; Returns.
    Done:
    rtl
.endproc
