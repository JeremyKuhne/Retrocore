; retrocore: style=strict
;; Macintosh SE ROM: the search for a font ($419832-$419D01)
;;
;; <FindFont> looks for a <FontFamily> first, which names a font for each size and style, and without one for a 'FONT'
;; resource by the font's number and the size. If the size isn't there, QuickDraw scales another one: twice as large,
;; half as large, or the nearest. With <FScaleDisable>, it is scaled only by a power of 2, or three quarters of such a
;; power, and the widths and the heights make up for the rest. If the font has no size at all, or can't be loaded,
;; others take its place in turn (<FindFont::NotThere>).

;; The number of the font Geneva, for a font that isn't there.
;; Also: geneva (INSIDEMAC3)
GENEVA_FONT = 3

;; The fonts from this number on belong to scripts other than the Roman one, 512 to each. The first one of each stands
;; in for the others.
SCRIPT_FONTS = $4000

;; What the number of a script's first font has of a font's number.
FIRST_OF_SCRIPT = $FE00

;; What a font's number divided by 512 is less for the script's number. All fonts under <SCRIPT_FONTS> are the script
;; 0's.
SCRIPT_BASE = $1F

;; Finds the font that fits a request best, loads it, and works out how to scale it. If there is none, or if another
;; request came in between, this doesn't return.
;; In: a3 = the <FontRequest>, with the real family and size, a6 = the <FontFrame>, FontDeviceTable = what the device
;;   needs, LastFontAnswer = the style that was asked for, in <FontAnswer::STYLE_LEFT>
;; Out: a4 = where the font's widths are in <LastFOND>, or 0, LastFontAnswer = the font, its scale and what it doesn't
;;   have of the style; the <WidthTable> in use has the size and the factors
;; Keeps: a3, a5-a7
.proc FindFont
    suba.l a4,a4
    move.w [FontRequest::SIZE,a3],d5
    move.w [a3],d3

    ; The size, times the request's scale and the device's dots to an inch, by 80, and rounded.
    suba.w #4 + 4 + 4 + 2,a7
    move.w [FontDeviceTable + FontDevice::DOTS_ACROSS].w,-[a7]
    move.w #FONT_DOTS_PER_INCH,-[a7]
    Trap FixRatio
    subq.w #4,a7
    move.w [FontRequest::NUMERATORS + Point::ACROSS,a3],-[a7]
    move.w [FontRequest::DENOMINATORS + Point::ACROSS,a3],-[a7]
    Trap FixRatio
    Trap FixMul
    clr.w -[a7]
    move.w d5,-[a7]
    Trap FixMul
    Trap FixRound

    ; The family, unless it is the last one. The last one gets its handle's state back.
    cmp.w [LastFamily].w,d3
    beq HasFamily
    movea.l [LastFOND].w,a0
    move.b [FamilyState].w,d0
    Trap HSetState
    move.w d3,d1
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    bsr.w GetFamily::Get
    beq SetFamily
    movea.l [a0],a1
    move.b [a1],[FamilyFlags].w
    Trap HGetState
    move.b d0,[FamilyState].w
    Trap HNoPurge
    SetFamily:
    cmpi.b #-1,[FontAttempt].w ; another request came in between
    beq.w NotThereAfterSize
    move.w d3,[LastFamily].w
    move.l a0,[LastFOND].w
    HasFamily:
    move.l [LastFOND].w,d0
    bne.w SearchFamily
    cmpi.w #FAMILY_ONLY_FONT,d3
    bcs FindWithoutFamily
    bra.w NotThereAfterSize

    ; Looks for the size in D0 of the font in D3.
    TrySize:
    andi.w #$FF80,d3
    or.w d0,d3
    bsr.w GetFont
    bvs.w NotThereAfterTry
    rts

    ; Looks for the size, for twice that, if it is under 64, and for half of it, if it is even.
    FindWithoutFamily:
    move.w [a7]+,d0
    bne HasSize
    moveq #1,d0
    HasSize:
    andi.w #$007F,d0
    asl.w #7,d3
    or.w d0,d3
    move.w d0,d7
    bsr.w GetFont
    bvs.w NotThere
    bne Found
    move.w d3,d4
    move.w d7,d0
    cmpi.w #64,d0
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
    bvs.w NotThere
    beq NextSize

    ; D6 is the wanted size by the one that was found.
    Found:
    move.l a0,[LastFontAnswer + FontAnswer::FONT].w
    bsr.w MakeHeights
    subq.w #4,a7
    move.w [FontRequest::SIZE,a3],-[a7]
    move.w d3,-[a7]
    andi.w #$007F,[a7]
    Trap FixRatio
    move.l [a7]+,d6
    bsr.w GetWidthTable
    move.w d3,[WidthTable::SIZE_FOUND,a0] ; without a family, the font's number is in it, too
    move.l [LastFontAnswer + FontAnswer::FONT].w,[WidthTable::FONT,a0]
    moveq #0,d5 ; down
    bsr SetScale
    moveq #2,d5 ; and across

    ; The scale is the request's, times the device's dots to an inch by 80, times D6: D1, with 8 bits of fraction.
    SetScale:
    suba.w #4 + 4 + 4,a7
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
    move.w d0,[0,a0,d5.w]
    move.w #FACTOR_ONE,[4,a0,d5.w]
    move.l [SearchFamily::One,pc],d1
    tst.b [FScaleDisable].w
    beq SetFactor
    moveq #0,d1
    move.w d0,d1

    ; With <FScaleDisable>, QuickDraw's part is D0, a power of 2 or three quarters of one, and D1 is the rest, from 1 to
    ; 2, for the widths and the heights.
    move.w #FACTOR_ONE,d0
    CheckDouble:
    cmpi.w #2 * FACTOR_ONE,d1
    bcs CheckHalf
    asl.w #1,d0
    asr.w #1,d1
    bra CheckDouble
    CheckHalf:
    cmpi.w #3 * FACTOR_ONE / 4,d1
    bcc CheckThreeQuarters
    asr.w #1,d0
    asl.w #1,d1
    bra CheckHalf
    CheckThreeQuarters:
    cmpi.w #FACTOR_ONE,d1
    bcc HasParts
    move.w d0,d2
    add.w d0,d0
    add.w d2,d0
    asr.w #2,d0
    asl.w #2,d1
    divu #3,d1
    ext.l d1
    HasParts:
    move.w d0,[0,a0,d5.w]
    asl.l #8,d1
    SetFactor:
    tst.w d5
    beq IsDown
    move.l d1,[AcrossFactor].w
    bra FactorDone
    IsDown:
    move.l d1,[DownFactor].w
    FactorDone:
    movea.l [WidthTabHandle].w,a1
    movea.l [a1],a1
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
    bmi NotThere
    bra OtherWay
    EndWithScaling:
    neg.w d6
    bpl NotThere
    OtherWay:
    move.w d4,d3
    bra.w NextSize

    ; From <TrySize>: takes its return address off, too.
    NotThereAfterTry:
    addq.w #2,a7

    ; The same with the size on the stack.
    NotThereAfterSize:
    addq.w #2,a7

    ; The font isn't there, or can't be loaded: takes the return address of <FindFont> or <LoadFont> off, and goes back
    ; to <TakeFont::TryFont> with the next font of <Attempts>, or, if another request came in between, with the same
    ; one.
    NotThere:
    addq.w #4,a7
    move.w [a3],d3
    moveq #0,d0
    move.b [FontAttempt].w,d0
    bpl NextAttempt
    bsr.w ForgetWidths::MarkCurrent
    clr.b [FontAttempt].w
    bra SetFont
    NextAttempt:
    addq.b #2,[FontAttempt].w
    move.w [Attempts,pc,d0.w],d0
    jsr [Attempts,pc,d0.w]
    SetFont:
    movea.l [FontFrame::ORIGINAL,a6],a1
    move.w d3,[a3]
    move.w [FontRequest::SIZE,a1],[FontRequest::SIZE,a3]
    bra.w TakeFont::TryFont

    ;; What to try in place of a font, by <FontAttempt>: routines that give another font's number in D3 for the one
    ;; there, as words from here.
    Attempts:
    .dbyt TryApplicationFont - Attempts, TryFirstOfScript - Attempts, TrySystemFont - Attempts
    .dbyt UseSystemFile - Attempts, UseSystemFile - Attempts

    ; The application's font, if it is one of the same script.
    TryApplicationFont:
    move.w [ApFontID].w,d1
    CheckScript:
    moveq #9,d2
    lsr.w d2,d1
    subi.w #SCRIPT_BASE,d1
    bpl HasScript
    moveq #0,d1
    HasScript:
    move.w d3,d0
    lsr.w d2,d0
    subi.w #SCRIPT_BASE,d0
    bpl HasWanted
    moveq #0,d0
    HasWanted:
    cmp.w d0,d1
    bne NotThere
    move.w [ApFontID].w,d3
    rts

    ; The first font of the script, or Geneva.
    TryFirstOfScript:
    cmpi.w #SCRIPT_FONTS,d3
    bcs UseGeneva
    andi.w #FIRST_OF_SCRIPT,d3
    rts
    UseGeneva:
    moveq #GENEVA_FONT,d3
    rts

    ; This looks if the system's font is one of the same script. It gives the application's font's number then, but
    ; <TakeFont::TryFont> puts 0 in its place, the system's font, as <FontAttempt> is <SYSTEM_FONT_ATTEMPT> now.
    TrySystemFont:
    move.w [SysFontFam].w,d1
    bra CheckScript

    ; <FMSwapFont> goes on here for a request that comes in while another one is worked on, in the middle of a third.
    FindSystemFont:
    link a6,#FontFrame::LOCALS
    movem.l d3-d7/a2-a4,-[a7]
    movea.l [FontFrame::ORIGINAL,a6],a3
    bsr UseSystemFile
    bra.w TakeFont::HasFrame

    ; The font 0 from the System file, or the ROM.
    UseSystemFile:
    move.w [CurMap].w,[FontFrame::SAVED_MAP,a6]
    move.w [SysMap].w,[CurMap].w
    moveq #0,d3
    rts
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

;; Loads a family's font: an 'NFNT' resource, or a 'FONT' one.
;; In: a0 = the font's style and its resource's number, in <FontFamily::FONTS>, a6 = the <FontFrame>
;; Out: a0 = a handle to it, or 0, zero = set for 0, overflow = set if another request came in between,
;;   FontFrame::STYLE = its style, a word, FontFrame::RESOURCE = the number of its resource, a word
;; Keeps: d3-d7, a2-a7
.proc GetFamilyFont
    move.l [a0],d0
    move.l d0,[FontFrame::STYLE,a6]

    ; The same for the resource's number in D0.
    HasNumber:
    move.w d0,-[a7]
    subq.w #4,a7
    move.l #FAMILY_FONT_RESOURCE,-[a7]
    move.w d0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap GetResource
    move.l [a7]+,d0
    beq GetFont::LookInRom
    addq.w #2,a7
    bra GetFont::HasHandle
.endproc

;; Finds a 'FONT' resource, in the ROM too, without loading it.
;; In: d1 = its number: the font's times 128, and the size
;; Out: a0 = a handle to it, or 0, zero = set for 0
;; Keeps: d3-d7, a2-a7
.proc FindFontResource
    move.w #FIND_IN_ROM,[RomMapInsert].w
    move.w d1,-[a7]
    bra GetFont::Get
.endproc

;; Loads a 'FONT' resource, in the ROM too.
;; In: d3 = its number: the font's times 128, and the size
;; Out: a0 = a handle to it, or 0, zero = set for 0, overflow = set if another request came in between
;; Keeps: d3-d7, a2-a7
.proc GetFont
    move.w d3,-[a7]

    ; <GetFamilyFont> goes on here, with the number on the stack.
    LookInRom:
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Get:
    move.w [a7]+,d0
    subq.w #4,a7
    move.l #FONT_RESOURCE,-[a7]
    move.w d0,-[a7]
    Trap GetResource
    move.l [a7]+,d0

    ; The flags: zero is bit 2, and overflow bit 1.
    HasHandle:
    movea.l d0,a0
    seq d0
    andi.w #1 << 2,d0
    cmpi.b #-1,[FontAttempt].w
    bne SetFlags
    bset #1,d0
    SetFlags:
    move d0,ccr
    rts
.endproc

;; Loads the first font of a size in a family. The sizes are in order, and the plain font is the first of each.
;; In: d3 = the size, a word, a2 = a handle to the <FontFamily>, a6 = the <FontFrame>
;; Out: a0 = a handle to the font, unless zero = set for none, overflow = set if another request came in between
;; Keeps: d3-d7, a2-a7
.proc GetFamilySize
    movea.l [a2],a0
    lea [FontFamily::FONTS,a0],a0
    move.w [a0]+,d1
    NextFont:
    cmp.w [a0]+,d3
    beq GetFamilyFont
    blt NotFound
    addq.w #4,a0
    dbf d1,NextFont
    NotFound:
    moveq #0,d0
    rts
.endproc

;; The part of <FindFont> that looks for the size and the style in a family.
;; In: (a7) = the size, a word, which it takes off, d0 = a handle to the <FontFamily>, a3 = the <FontRequest>, a6 = the
;;   <FontFrame>, LastFontAnswer = the style that was asked for, in <FontAnswer::STYLE_LEFT>
.proc SearchFamily
    move.w [a7]+,d5 ; the size
    movea.l d0,a2
    move.w d5,d3
    bsr GetFamilySize
    bvs NotThere
    bne SizeTried
    tst.b [FScaleDisable].w
    bne FindNearest
    add.w d3,d3
    bsr GetFamilySize
    bvs NotThere
    bne SizeTried
    move.w d5,d3
    lsr.w #1,d3
    bcs FindNearest
    bsr GetFamilySize
    bvs NotThere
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
    bsr GetFamilySize
    bvs NotThere
    beq NotThere
    ChooseStyle:
    move.l a0,d0

    ; The size is there. Of its fonts, takes the one with the same style, or else the one with the most of it. One with
    ; more than was asked for is only taken if all have more: the first then. D4 is how much it has, by <StyleWeights>,
    ; or -1 for one with more.
    movea.l [a2],a0
    lea [FontFamily::FONTS,a0],a0
    move.w [a0]+,d1
    NextFont:
    cmp.w [a0],d3
    beq HasSize
    addq.w #FAMILY_FONT_BYTES,a0
    dbf d1,NextFont
    NotThere:
    bra.w FindFont::NotThere

    ;; How much each bit of <TextStyle> counts: bold 4, italic 8, underlined 1, an outline 3, a shadow 3, closer 2,
    ;; farther 1.
    StyleWeights:
    .byte $04, $08, $01, $03, $03, $02, $01, $00
    HasSize:
    moveq #0,d2
    addq.w #2,a0
    moveq #-2,d4 ; less than any
    move.b [FontRequest::STYLE,a3],d2
    NextStyle:
    move.w [a0],d6
    cmp.w d6,d2
    bne WeighStyle
    movea.l a0,a1
    bra HasStyle
    WeighStyle:
    moveq #-1,d5
    move.w d2,d7
    not.w d7
    and.w d6,d7
    bne CompareStyle ; it has more than was asked for: -1
    moveq #0,d5
    moveq #8 - 1,d7
    and.w d2,d6
    NextBit:
    asl.b #1,d6
    bcc CountBit
    add.b [StyleWeights,pc,d7.w],d5
    CountBit:
    dbf d7,NextBit
    CompareStyle:
    cmp.w d5,d4
    bge SkipStyle
    move.w d5,d4
    movea.l a0,a1
    SkipStyle:
    addq.w #4,a0
    cmp.w [a0]+,d3
    dbne d1,NextStyle

    ; Loads it, if it isn't the size's first one, which is loaded already and stays if that fails.
    HasStyle:
    move.w [a1]+,d6
    move.w [FontFrame::RESOURCE,a6],d1
    cmp.w [a1],d1
    movea.l d0,a0
    beq HasFont
    move.l a0,d4
    move.w [a1],d0
    bsr.w GetFamilyFont::HasNumber
    bvs NotThere
    bne HasFont
    movea.l d4,a0
    move.w [FontFrame::STYLE,a6],d6
    HasFont:
    not.w d6
    and.b d6,[LastFontAnswer + FontAnswer::STYLE_LEFT].w

    ; The family's widths: a table for each of some styles, a word with the style and the widths. It takes the one with
    ; the same style, or else the one with the most of it, but none with more than was asked for, by <WidthWeights>. If
    ; that is plain text's, the widths aren't used, unless plain text was asked for. If all tables have more, this takes
    ; an address that is none: a mistake.
    movea.l [a2],a1
    move.w [FontFamily::LAST,a1],d1
    beq Done ; it has no table
    clr.w [FontFrame::WIDTHS_STYLE,a6]
    sub.w [FontFamily::FIRST,a1],d1
    addq.w #4,d1 ; the style, the missing symbol and the space after it, too
    add.w d1,d1
    move.l [FontFamily::WIDTHS,a1],d0
    beq Done
    adda.l d0,a1
    move.w [a1]+,d2
    bmi Done
    moveq #-1,d4
    moveq #0,d0
    NextWidths:
    move.b [FontRequest::STYLE,a3],d0
    cmp.w [a1],d0
    beq HasWidths
    not.w d0
    and.w [a1],d0
    bne SkipWidths
    moveq #0,d5
    move.b [FontRequest::STYLE,a3],d0
    and.w [a1],d0
    moveq #8 - 1,d7
    NextWeight:
    asl.b #1,d0
    bcc CountWeight
    add.b [WidthWeights,pc,d7.w],d5
    CountWeight:
    dbf d7,NextWeight
    cmp.w d5,d4
    bge SkipWidths
    move.w d5,d4
    move.l a1,d6
    SkipWidths:
    adda.w d1,a1
    dbf d2,NextWidths
    tst.w d4
    beq Done
    movea.l d6,a1
    HasWidths:
    move.w [a1]+,[FontFrame::WIDTHS_STYLE,a6]
    suba.l [a2],a1
    movea.l a1,a4
    Done:
    bra.w FindFont::Found

    ;; How much each bit of <TextStyle> counts for the widths: bold 1, italic 3, underlined 5, an outline 4, a shadow 4,
    ;; closer 2, farther 2.
    WidthWeights:
    .byte $01, $03, $05, $04, $04, $02, $02, $00

    ;; One, as a fixed-point number.
    One:
    .byte $00, $01, $00, $00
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
