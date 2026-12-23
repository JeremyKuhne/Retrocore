; retrocore: style=strict
;; Macintosh Plus ROM: the search for a font ($40ECB6-$40F0BF)
;;
;; <FindFont> looks for a <FontFamily> first, which names a font for each size and style, and without one for a 'FONT'
;; resource by the font's number and the size. If the size isn't there, QuickDraw scales another one: twice as large,
;; half as large, or the nearest. With <FScaleDisable>, it is scaled only to 1, 2 or a higher power of 2 times, or by
;; the halves and three quarters that QuickDraw does quickly, and the widths and the heights make up for the rest.

;; Finds the font that fits a request best, loads it, and works out how to scale it.
;; In: a3 = the <FontRequest>, FontDeviceTable = what the device needs, LastFontAnswer = the style that was asked for,
;;   in <FontAnswer::STYLE_LEFT>
;; Out: a4 = where the font's widths are in <LastFOND>, or 0, LastFontAnswer = the font, its scale and what it doesn't
;;   have of the style; the table of <WidthPtr> has the size and the factors
;; Keeps: a2-a3, a5-a7
.proc FindFont
    clr.b [SecondFamily].w
    suba.l a4,a4
    bsr.w SwapFont::GetSize
    move.w d0,d5
    move.w [a3],d3
    ChooseFamily:
    bne HasFamily ; 0 is the system's font
    move.w [SysFontFam].w,d3
    HasFamily:
    cmpi.w #APPLICATION_FONT,d3
    bne HasNumber
    UseApplicationFont:
    move.w [ApFontID].w,d3

    ; The size, times the request's scale and the device's dots to an inch, by 80, and rounded.
    HasNumber:
    suba.w #$000E,a7
    move.w [FontDeviceTable + FontDevice::DOTS_ACROSS].w,-[a7]
    move.w #FONT_DOTS_PER_INCH,-[a7]
    bsr DivideWords
    subq.w #4,a7
    move.w [FontRequest::NUMERATORS + Point::ACROSS,a3],-[a7]
    move.w [FontRequest::DENOMINATORS + Point::ACROSS,a3],-[a7]
    bsr DivideWords
    bsr.w MultiplyFixed
    clr.w -[a7]
    bsr.w SwapFont::GetSize
    move.w d0,-[a7]
    bsr.w MultiplyFixed
    move.w [a7]+,d0
    move.w [a7]+,d1
    bpl Rounded
    addq.w #1,d0
    Rounded:
    move.w d0,[a7]
    TryFamily:
    bsr.w GetFamily
    bne.w SearchFamily
    cmpi.w #FAMILY_ONLY_FONT,d3
    bcs FindWithoutFamily
    bra.w SearchFamily::NoFamily

    ; Looks for the size in D0 of the font in D3.
    TrySize:
    andi.w #$FF80,d3
    or.w d0,d3
    bra.w GetFont

    ; Looks for the size, for twice that, if it is under 64, and for half of it, if it is even.
    FindWithoutFamily:
    move.w [a7]+,d0
    andi.w #$007F,d0
    asl.w #7,d3
    or.w d0,d3
    move.w d0,d7
    bsr.w GetFont
    bne Found
    move.w d3,d4
    move.w d7,d0
    cmpi.w #$0040,d0
    bge TryHalf
    add.w d0,d0
    bsr TrySize
    bne Found
    TryHalf:
    move.w d7,d0
    lsr.w #1,d0
    bcs TryNearest
    bsr TrySize
    bne Found

    ; Then for the next larger ones, and last the smaller ones, or, without scaling, the smaller ones first. D6 is the
    ; step.
    TryNearest:
    move.w d4,d3
    moveq #1,d6
    tst.b [FScaleDisable].w
    beq NextSize
    moveq #-1,d6
    NextSize:
    add.w d6,d3
    andi.w #$007F,d3
    beq.w EndOfSizes
    move.w d4,d0
    andi.w #$FF80,d0
    or.w d0,d3
    bsr.w GetFont
    beq NextSize

    ; D6 is the wanted size by the one that was found.
    Found:
    move.l a0,[LastFontAnswer + FontAnswer::FONT].w
    bsr.w MakeHeights
    bsr.w SwapFont::GetSize
    subq.w #4,a7
    move.w d0,-[a7]
    move.w d3,-[a7]
    andi.w #$007F,[a7]
    bsr.w DivideWords
    move.l [a7]+,d6
    movea.l [WidthPtr].w,a0
    move.w d3,[WidthTable::SIZE_FOUND,a0] ; without a family, the font's number is in it, too
    moveq #0,d5 ; down
    bsr SetScale
    moveq #2,d5 ; and across

    ; The scale is the request's, times the device's dots to an inch by 80, times D6: D1, with 8 bits of fraction.
    SetScale:
    suba.w #$000C,a7
    move.w [FontRequest::NUMERATORS,a3,d5.w],-[a7]
    move.w [FontRequest::DENOMINATORS,a3,d5.w],-[a7]
    bsr.w DivideWords
    subq.w #4,a7
    lea [FontDeviceTable].w,a0
    move.w [0,a0,d5.w],-[a7]
    move.w #FONT_DOTS_PER_INCH,-[a7]
    bsr.w DivideWords
    bsr.w MultiplyFixed
    move.l d6,-[a7]
    bsr.w MultiplyFixed
    lea [LastFontAnswer + FontAnswer::NUMERATORS].w,a0
    move.l [a7]+,d0
    lsr.l #8,d0
    move.w d0,[0,a0,d5.w]
    moveq #0,d1
    move.w d0,d1
    move.w #FACTOR_ONE,[4,a0,d5.w]
    tst.b [FScaleDisable].w
    beq SaveAcross

    ; With <FScaleDisable>, QuickDraw's part is D0, a power of 2 or three quarters of one, and D1 is the rest, from 1 to
    ; 2, for the widths and the heights.
    move.w #FACTOR_ONE,d0
    CheckDouble:
    cmpi.w #2 * FACTOR_ONE,d1
    blt CheckHalf
    asl.w #1,d0
    asr.w #1,d1
    bra CheckDouble
    CheckHalf:
    cmpi.w #3 * FACTOR_ONE / 4,d1
    bge CheckThreeQuarters
    asr.w #1,d0
    asl.w #1,d1
    bra CheckHalf
    CheckThreeQuarters:
    cmpi.w #FACTOR_ONE,d1
    bge HasParts
    move.w d0,d2
    add.w d0,d0
    add.w d2,d0
    asr.w #2,d0
    asl.w #2,d1
    ext.l d1
    divu #3,d1
    ext.l d1
    HasParts:
    move.w d0,[0,a0,d5.w]
    asl.l #8,d1
    tst.w d5
    beq SaveDown
    cmp.l [AcrossFactor].w,d1
    SaveAcross:
    beq SaveScale ; with scaling always
    move.l d1,[AcrossFactor].w
    movea.l [WidthTabHandle].w,a0 ; the table in use, with other widths, doesn't serve any more
    movea.l [a0],a0
    clr.l [WidthTable::FONT,a0]
    moveq #-1,d2
    move.w d2,[WidthTable::FAMILY,a0]
    bra SaveScale
    SaveDown:
    cmp.l [DownFactor].w,d1
    beq SaveScale
    move.l d1,[DownFactor].w

    ; With scaling, D1 is the scale itself here, so the table gets something else than the factor, but nothing uses it
    ; then.
    SaveScale:
    movea.l [WidthPtr].w,a1
    lea [WidthTable::DOWN_SCALE,a1],a1
    move.w d0,[0,a1,d5.w]
    asr.l #8,d1
    move.w d1,[WidthTable::DOWN_FACTOR - WidthTable::DOWN_SCALE,a1,d5.w]
    rts

    ; All sizes one way are through: starts again the other way, or gives up after both.
    EndOfSizes:
    tst.b [FScaleDisable].w
    beq EndWithScaling
    neg.w d6
    bmi NoSize
    bra OtherWay
    EndWithScaling:
    neg.w d6
    bpl NoSize
    OtherWay:
    move.w d4,d3
    bra.w NextSize

    ; The font isn't there at all: takes the application's font, and if that isn't either, the system's.
    NoSize:
    not.b [SecondFamily].w
    bne.w UseApplicationFont
    moveq #0,d3
    bra.w ChooseFamily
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

;; Loads the first font of a size in a family. The sizes are in order, and the plain font is the first of each.
;; In: d3 = the size, a word, a2 = a handle to the <FontFamily>
;; Out: d0 = a handle to the font, or 0, zero = set for 0
;; Keeps: d3-d7, a2-a7
.proc GetFamilySize
    movea.l [a2],a0
    lea [FontFamily::FONTS,a0],a0
    move.w [a0]+,d1
    NextFont:
    cmp.w [a0]+,d3
    beq HasSize
    blt NotFound
    addq.w #4,a0
    dbf d1,NextFont
    NotFound:
    moveq #0,d0
    rts
    HasSize:
    move.l [a0],d0
    move.l d0,[LastFontAnswer + FontAnswer::FONT].w ; for now, its style and its resource's number

    ; Falls into <GetFamilyFont>.
.endproc

;; Loads a family's font: an 'NFNT' resource, or a 'FONT' one.
;; In: d0 = the resource's number, a word
;; Out: d0 = a handle to it, or 0, zero = set for 0
;; Keeps: d3-d7, a2-a7
.proc GetFamilyFont
    move.l d0,-[a7]
    subq.w #4,a7
    move.l #FAMILY_FONT_RESOURCE,-[a7]
    move.w d0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResource
    move.l [a7]+,d0
    beq TryOldType
    addq.w #4,a7
    rts
    TryOldType:
    move.l [a7],d0
    move.l #FONT_RESOURCE,-[a7]
    move.w d0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResource
    move.l [a7]+,d0
    rts
.endproc

;; The part of <FindFont> that looks for the size and the style in a family.
;; In: (a7) = the size, a word, which it takes off, d0 = a handle to the <FontFamily>, a3 = the <FontRequest>,
;; LastFontAnswer = the style that was asked for, in <FontAnswer::STYLE_LEFT>
.proc SearchFamily
    move.w [a7]+,d5 ; the size
    move.l a2,-[a7]
    movea.l d0,a2
    move.w d5,d3
    bsr GetFamilySize
    bne SizeTried
    tst.b [FScaleDisable].w
    bne FindNearest
    add.w d3,d3
    bsr GetFamilySize
    bne SizeTried
    move.w d5,d3
    lsr.w #1,d3
    bsr GetFamilySize
    SizeTried:
    bne ChooseStyle

    ; The nearest size: D1, with D2 how far that is. Without scaling, it is the nearest smaller one, if there is any.
    FindNearest:
    movea.l [a2],a0
    lea [FontFamily::FONTS,a0],a0
    move.w [a0]+,d4
    moveq #0,d1
    moveq #$7F,d2
    NextNearest:
    move.w d5,d0
    sub.w [a0],d0
    bpl Compare
    tst.b [FScaleDisable].w
    beq Larger
    tst.w d1
    bne TryNearest
    Larger:
    neg.w d0
    Compare:
    cmp.w d2,d0
    bgt SkipSize
    move.w d0,d2
    move.w [a0],d1
    SkipSize:
    addq.w #FAMILY_FONT_BYTES,a0
    dbf d4,NextNearest
    TryNearest:
    move.w d1,d3
    bsr.w GetFamilySize
    bne ChooseStyle

    ; The family has no font that can be loaded: goes on without it.
    NotInFamily:
    movea.l [a7]+,a2
    move.w d5,-[a7]
    move.w [a3],d3
    NoFamily:
    cmpi.w #APPLICATION_FONT,d3
    bne CheckScript
    move.w [ApFontID].w,d3
    UseNumber:
    bra.w FindFont::FindWithoutFamily

    ; The numbers from $4000 on are for other scripts, 512 for each. Takes the script's first font that there is, from
    ; the start of its numbers.
    CheckScript:
    cmpi.w #$4000,d3
    bcs UseNumber
    tst.b [SecondFamily].w
    bne NextNumber
    st [SecondFamily].w
    andi.w #$FE00,d3
    TryNumber:
    bra.w FindFont::TryFamily
    NextNumber:
    addq.w #1,d3
    move.w d3,d0
    andi.w #$01FF,d0
    bne TryNumber
    clr.b [SecondFamily].w
    addq.w #2,a7
    bra.w FindFont::UseApplicationFont

    ; The size is there. Of its fonts, takes the one with the same style, or else the one with the most of it, but none
    ; with more than was asked for. D4 is how much that is, by <StyleWeights>.
    ChooseStyle:
    movea.l [a2],a0
    lea [FontFamily::FONTS,a0],a0
    move.w [a0]+,d1
    NextFont:
    cmp.w [a0],d3
    beq HasSize
    addq.w #FAMILY_FONT_BYTES,a0
    dbf d1,NextFont
    bra NotInFamily
    SameStyle:
    movea.l a0,a1
    bra HasStyle
    HasSize:
    addq.w #2,a0
    moveq #0,d4
    move.b [FontRequest::STYLE,a3],d2
    NextStyle:
    move.w [a0]+,d6
    cmp.b d6,d2
    beq SameStyle
    move.w d2,d7
    not.w d7
    and.b d6,d7
    bne SkipStyle
    moveq #0,d1
    moveq #8 - 1,d7
    NextBit:
    btst d7,d2
    beq CountBit
    btst d7,d6
    beq CountBit
    add.b [StyleWeights,pc,d7.w],d1
    CountBit:
    dbf d7,NextBit
    cmp.w d1,d4
    bge SkipStyle
    move.w d1,d4
    movea.l a0,a1
    SkipStyle:
    addq.w #4,a0
    cmp.w [-2,a0],d3
    beq NextStyle ; the next font's size

    ; A1 is after the style of the font to take. If all that there is has none of the style, nothing has set it, and it
    ; is what the last trap left: a mistake, it seems. The font that is loaded, the plain one, then serves in most
    ; cases.
    HasStyle:
    move.w [-2,a1],d6
    move.w [LastFontAnswer + FontAnswer::FONT + 2].w,d1
    cmp.w [a1],d1
    beq FontLoaded
    move.l d0,-[a7]
    move.w [a1],d0
    bsr.w GetFamilyFont
    bne NewFont
    move.l [a7]+,d0
    move.w [LastFontAnswer + FontAnswer::FONT].w,d6
    FontLoaded:
    movea.l d0,a0
    not.w d6
    and.b d6,[LastFontAnswer + FontAnswer::STYLE_LEFT].w ; QuickDraw makes the rest of the style
    not.w d6

    ; Looks for the family's widths for that style.
    movea.l [a2],a1
    moveq #0,d1
    move.w [FontFamily::LAST,a1],d1
    sub.w [FontFamily::FIRST,a1],d1
    addq.w #3,d1
    add.w d1,d1
    move.l [FontFamily::WIDTHS,a1],d0
    beq Done
    adda.l d0,a1
    move.w [a1]+,d2
    bmi Done
    NextWidths:
    move.w [a1]+,d0
    cmp.b d0,d6
    beq HasWidths
    adda.l d1,a1
    dbf d2,NextWidths
    Done:
    movea.l [a7]+,a2
    bra.w FindFont::Found
    NewFont:
    addq.w #4,a7
    bra FontLoaded
    HasWidths:
    suba.l [a2],a1
    movea.l a1,a4
    bra Done

    ;; How much each bit of <TextStyle> counts: bold 4, italic 8, underlined 1, an outline 3, a shadow 3, closer 2,
    ;; farther 1.
    StyleWeights:
    .byte $04, $08, $01, $03, $03, $02, $01, $00
.endproc

;; The screen's <FontDevice>. An italic letter isn't wider, though *Inside Macintosh* gives 1 for it.
ScreenFontDevice:
    .dbyt FONT_DOTS_PER_INCH, FONT_DOTS_PER_INCH
    .byte 0, 1, 1 ; bold: smears once
    .byte FontAnswer::ITALIC - FontAnswer::BOLD, 8, 0
    .byte 0, 0, 0 ; underlined: the last three
    .byte FontAnswer::SHADOW - FontAnswer::BOLD, 1, 1 ; an outline
    .byte FontAnswer::SHADOW - FontAnswer::BOLD, 2, 2 ; a shadow
    .byte 0, 0, $FF ; closer together: -1
    .byte 0, 0, 1 ; farther apart
    .byte 1, 1, 1 ; under the line, around letters, and thick

;; Bytes that nothing in the ROM uses. What they were for isn't known.
UnusedFontData:
    .byte $00, $77, $7A, $3B, $C9, $35, $30, $19, $80, $AF, $30, $18, $7A, $60, $18, $09
    .byte $00, $60, $31, $98, $09, $72, $7B, $BA, $49, $BF, $E0, $9D, $01, $02, $20, $BF
    .byte $40, $88, $01, $F1, $FE, $02, $0A, $81, $BC, $04, $07, $03, $9A, $08, $04, $0F
    .byte $80, $99, $1F, $C0, $37, $60, $B9, $0F, $04, $03, $DF, $0F, $98, $08, $37, $60
    .byte $1F, $C1, $A8, $04, $0F, $80, $02, $02, $9A, $01, $04, $87, $08, $18
