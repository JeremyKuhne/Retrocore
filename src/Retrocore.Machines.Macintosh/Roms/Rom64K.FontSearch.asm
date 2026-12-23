; retrocore: style=strict
;; Macintosh 64K ROM: the search for a font ($40B414-$40B5B1)
;;
;; <FindFont> looks for a 'FONT' resource by the font's number and the size. If the size isn't there, QuickDraw scales
;; another one: twice as large, half as large, the next larger one, or else the next smaller one. With <FScaleDisable>,
;; it isn't scaled.

;; Looks for the font that fits a request best, and for the scale that makes it fit.
;; In: a3 = the <FontRequest>
;; Out: a7 = as before; <LastFontAnswer> has the font, the numerators and the denominators
;; Keeps: a2-a6
.proc FindFont
    bsr GetFontSize
    move.w [a3],d3
    cmpi.w #APPLICATION_FONT,d3
    bne HasNumber
    UseApplicationFont:
    move.w [ApFontID].w,d3

    ; The size, times the request's scale and the device's dots to an inch, by <FONT_DOTS_PER_INCH>, and rounded.
    HasNumber:
    suba.w #$000E,a7
    move.w [FontDeviceTable + FontDevice::DOTS_ACROSS].w,-[a7]
    move.w #FONT_DOTS_PER_INCH,-[a7]
    Trap FixRatio
    subq.w #4,a7
    move.w [FontRequest::NUMERATORS + Point::ACROSS,a3],-[a7]
    move.w [FontRequest::DENOMINATORS + Point::ACROSS,a3],-[a7]
    Trap FixRatio
    Trap FixMul
    clr.w -[a7]
    move.w [FontRequest::SIZE,a3],-[a7]
    bne HasSize
    move.b [DefaultFontSize].w,[1,a7]
    HasSize:
    Trap FixMul
    Trap FixRound

    ; Looks for the size, for twice that, if it is under 64, and for half of it, if it is even.
    move.w [a7]+,d0
    andi.w #FONT_SIZE_MASK,d0
    asl.w #7,d3
    or.w d0,d3
    move.w d0,d7
    bsr.w GetFont
    bne Found
    move.w d3,d4
    move.w d7,d0
    cmpi.w #(FONT_SIZE_MASK + 1) / 2,d0
    bge TryHalf
    add.w d0,d0
    bsr SetFontSize
    bsr.w GetFont
    bne Found
    TryHalf:
    move.w d7,d0
    lsr.w #1,d0
    bcs TryNearest
    bsr SetFontSize
    bsr.w GetFont
    bne Found

    ; Then for the next larger ones, and last for the smaller ones. D6 is the step.
    TryNearest:
    move.w d4,d3
    moveq #1,d6
    NextSize:
    add.w d6,d3
    andi.w #FONT_SIZE_MASK,d3
    beq NoMoreSizes
    move.w d4,d0
    andi.w #~FONT_SIZE_MASK & $FFFF,d0
    or.w d0,d3
    bsr.w GetFont
    beq NextSize

    ; D6 is the wanted size by the one that was found.
    Found:
    move.l a0,[LastFontAnswer + FontAnswer::FONT].w
    bsr.w GetFontSize
    subq.w #4,a7
    move.w d5,-[a7]
    move.w d3,-[a7]
    andi.w #FONT_SIZE_MASK,[a7]
    Trap FixRatio
    move.l [a7]+,d6
    moveq #0,d5 ; down
    bsr SetScale
    moveq #2,d5 ; and across

    ; The scale is the request's, times the device's dots to an inch by <FONT_DOTS_PER_INCH>, times D6, rounded to 1/16.
    ; The numerator has 8 bits of fraction, and the denominator is 1.
    SetScale:
    suba.w #$000C,a7
    move.w [FontRequest::NUMERATORS,a3,d5.w],-[a7]
    move.w [FontRequest::DENOMINATORS,a3,d5.w],-[a7]
    Trap FixRatio
    subq.w #4,a7
    lea [FontDeviceTable].w,a0
    move.w [0,a0,d5.w],-[a7]
    move.w #FONT_DOTS_PER_INCH,-[a7]
    Trap FixRatio
    Trap FixMul
    move.l d6,-[a7]
    Trap FixMul
    lea [LastFontAnswer + FontAnswer::NUMERATORS].w,a0
    move.l [a7]+,d0
    lsr.l #8,d0
    addq.w #8,d0
    andi.w #$FFF0,d0
    move.w d0,[0,a0,d5.w]
    move.w #FACTOR_ONE,[4,a0,d5.w]
    tst.b [FScaleDisable].w
    beq ScaleDone
    move.w #FACTOR_ONE,[0,a0,d5.w]
    ScaleDone:
    rts

    ; After the smaller ones, too, the font has no size at all, and it is the application's font instead.
    NoMoreSizes:
    neg.w d6
    bpl.w UseApplicationFont
    move.w d4,d3
    bra.w NextSize
.endproc

;; Gets the <FontDevice> of a device from its driver, or the screen's.
;; In: d0 = <FontRequest::DEVICE>, a word, a3 = the <FontRequest>
;; Out: FontDeviceTable = what the device needs
;; Keeps: d3-d7, a2-a7
.proc GetFontDevice
    tst.w d0
    beq UseScreenFonts
    moveq #-1,d0
    move.b [FontRequest::DEVICE,a3],d0
    moveq #IO_PARAM_BYTES,d1
    suba.l d1,a7
    lea [IoParam::REFERENCE,a7],a0
    move.w d0,[a0]+
    move.w #FONT_DEVICE_CALL,[a0]+
    lea [FontDeviceTable].w,a1
    move.l a1,[a0]+
    move.w [FontRequest::DEVICE,a3],[a0]+
    movea.l a7,a0
    Trap Status
    adda.l d1,a7
    rts
.endproc

;; Sets <FontDeviceTable> to <ScreenFontDevice>.
;; Out: d0 = 0, FontDeviceTable = what the screen needs
;; Keeps: d1-d7, a2-a7
.proc UseScreenFonts
    lea [FontDeviceTable].w,a1
    lea [ScreenFontDevice,pc],a0
    moveq #FONT_DEVICE_BYTES,d0
    Trap BlockMove
    rts
.endproc

;; The screen's <FontDevice>.
ScreenFontDevice:
    .dbyt FONT_DOTS_PER_INCH, FONT_DOTS_PER_INCH
    .byte 0, 1, 1 ; bold: smears once
    .byte FontAnswer::ITALIC - FontAnswer::BOLD, 8, 1
    .byte 0, 0, 0 ; underlined: the last three
    .byte FontAnswer::SHADOW - FontAnswer::BOLD, 1, 1 ; an outline
    .byte FontAnswer::SHADOW - FontAnswer::BOLD, 2, 2 ; a shadow
    .byte 0, 0, $FF ; closer together: -1
    .byte 0, 0, 1 ; farther apart
    .byte 1, 1, 1 ; under the line, around letters, and thick

;; Bytes that nothing in the ROM uses. What they were for isn't known. The Plus's ROM has them, too.
UnusedFontData:
    .byte $00, $77, $7A, $3B, $C9, $35, $30, $19, $80, $AF
    .byte $30, $18, $7A, $60, $18, $09, $00, $60, $31, $98
    .byte $09, $72, $7B, $BA, $49, $BF, $E0, $9D, $01, $02
    .byte $20, $BF, $40, $88, $01, $F1, $FE, $02, $0A, $81
    .byte $BC, $04, $07, $03, $9A, $08, $04, $0F, $80, $99
    .byte $1F, $C0, $37, $60, $B9, $0F, $04, $03, $DF, $0F
    .byte $98, $08, $37, $60, $1F, $C1, $A8, $04, $0F, $80
    .byte $02, $02, $9A, $01, $04, $87, $08, $00
