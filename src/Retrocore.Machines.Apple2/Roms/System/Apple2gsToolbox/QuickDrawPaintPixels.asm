; retrocore: style=strict
;; <PaintPixels> ($3682-$3737). ROM 00 has it before <StdPixels>, and the later ROMs after <ScrollRect>.

;; PaintPixels: copies pixels between two images that a record describes, clipped by a region of the caller's or by
;; nothing.
;; Out: A = 0 or the error, carry = set for an error
.proc PaintPixels
    ;; The address of the record.
    Record = $09

    StartQuickDrawCall 4
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_2
    lda <PortKnown,x
    and #PORT_FAST
    sta <PortKnown,x
.endif
    lda Record,s
    sta Work
    tax
    lda Record + 1,s
    phb
    pha
    plb
    plb
    lda a:0,x
    sta Work2
    lda a:1,x
    sta Work2 + 1
    ldy #PORT_RECTANGLE - 2

    ;; Copies the description of the source.
    NextWord:
    tyx
    lda [Work2],y
    sta SourceScb,x
    dey
    dey
    bpl NextWord
    ldx Work
    lda a:4,x
    sta Work2
    lda a:5,x
    sta Work2 + 1
    ldy #PORT_RECTANGLE - 2

    ;; Copies the description of the target.
    NextTarget:
    tyx
    lda [Work2],y
    sta PortScb,x
    dey
    dey
    bpl NextTarget
    ldx Work
    lda a:8,x
    sta Work2
    lda a:9,x
    sta Work2 + 1
    ldy #6

    ;; Copies the source's rectangle.
    NextEdge:
    tyx
    lda [Work2],y
    sta SourceTop,x
    dey
    dey
    bpl NextEdge
    ldx Work
    lda a:12,x
    sta Work2
    lda a:13,x
    sta Work2 + 1
    lda [Work2]
    sta PortTop
    ldy #2
    lda [Work2],y
    sta PortLeft
.if ROM_VERSION != 0
    lda SourceBottom
    sec
    sbc SourceTop
    clc
    adc PortTop
    sta PortBottom
    lda SourceRight
    sec
    sbc SourceLeft
    clc
    adc PortLeft
    sta PortRight
.endif
    lda a:16,x
    sta TransferMode

.if ROM_VERSION = 0
    ; The regions of the port do not count: the first one is the caller's or the largest rectangle, and the second one
    ; the largest rectangle.
    lda a:18,x
    sta RegionA
    lda a:20,x
    sta RegionA + 2
    ora RegionA
    bne HaveRegion
    lda #EverywhereRegion
    sta RegionA
    lda #FIRMWARE_BANK >> 16
    sta RegionA + 2

    ;; Has the first region.
    HaveRegion:
    lda #EverywhereRegion
    sta RegionB
    lda #FIRMWARE_BANK >> 16
    sta RegionB + 2
.else
    ; The regions of the port do not count, so all three are the largest rectangle.
    lda #EverywhereRegion
    sta RegionA
    sta RegionB
    sta RegionC
    lda #FIRMWARE_BANK >> 16
    sta RegionA + 2
    sta RegionB + 2
    sta RegionC + 2
    lda a:18,x
    ora a:20,x
    beq Copy
    lda a:18,x
    sta RegionC
    lda a:20,x
    sta RegionC + 2
.endif

    ;; Copies the pixels.
    Copy:
    plb
.if ROM_VERSION != 0
    stz ClipToPort
.endif
    jsl FIRMWARE_BANK + CallPixels
    tax
.if ROM_VERSION = 0
    jmp ReturnBusy4::PullPageWithError
.else
    ldy #4
    jmp EndBusyCall::WithError
.endif
.endproc
