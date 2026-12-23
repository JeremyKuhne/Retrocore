; retrocore: style=strict
;; Macintosh SE ROM: the Font Manager's calls for programs ($419D02-$419FFD)
;;
;; The calls that find a font by its name or its number, that keep the last one in memory, and that change how fonts are
;; scaled. *Inside Macintosh*, Volumes III (INSIDEMAC3) to V (INSIDEMAC5), list them.

;; What <FontMetrics> gives. (INSIDEMAC4) has the first four by the names of <FontInfo>'s.
.enum FontMetricsRecord
    ;; How far the font goes over the line that it is on: a fixed-point number, as the next three.
    ASCENT = 0
    ;; How far it goes under it.
    DESCENT = 4
    ;; The space from one line of text to the next.
    LEADING = 8
    ;; The widest letter's width.
    WIDEST = 12
    ;; A handle to the <WidthTable>.
    ;; Also: wTabHandle (INSIDEMAC4)
    TABLE = 16
.endenum

;; Gets a font's name: the GetFontName trap.
;; In: 4(a7) = where the name goes, a text with its length first, 8(a7) = the font's number, a word
;; Out: a7 = after the two; the name is empty if there is no such font
;; Keeps: d3-d7, a2-a6
.proc GetFontName
    movea.l [a7]+,a1
    move.l [a7]+,d2
    move.w [a7]+,d1
    move.w #FIND_IN_ROM,[RomMapInsert].w
    bsr GetFamily
    bne HasFont
    cmpi.w #FAMILY_ONLY_FONT,d1
    bcc NotFound
    asl.w #7,d1 ; the name is on a font without a size
    bsr.w FindFontResource
    beq NotFound
    HasFont:
    move.l a0,-[a7]
    clr.l -[a7] ; not the number, nor the type
    clr.l -[a7]
    move.l d2,-[a7]
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Trap GetResInfo
    bra Done
    NotFound:
    movea.l d2,a0
    clr.b [a0]
    Done:
    jmp [a1]
.endproc

;; Gets a font's family.
;; In: d1 = the font's number, a word, <RomMapInsert> and the byte after it = whether to look in the ROM, and to load it
;; Out: a0 = a handle to the <FontFamily>, or 0, d0 = the same, zero = set for 0, d1 = the real number: <SysFontFam> for
;;   0, and <ApFontID> for <APPLICATION_FONT>
;; Keeps: d2-d7, a1-a7
.proc GetFamily
    tst.w d1
    bne CheckApplication
    move.w [SysFontFam].w,d1
    bra Get
    CheckApplication:
    cmpi.w #APPLICATION_FONT,d1
    bne Get
    move.w [ApFontID].w,d1

    ; The same for the number as it is.
    Get:
    subq.w #4,a7
    move.l #FAMILY_RESOURCE,-[a7]
    move.w d1,-[a7]
    Trap GetResource
    move.l [a7]+,d0
    movea.l d0,a0
    rts
.endproc

;; Finds if there is a font of a size, which needs no scaling: the RealFont trap.
;; In: 4(a7) = the size, a word, or 0 for the usual one, 6(a7) = the font's number, a word
;; Out: a7 = after the two, (a7) = 1 if there is one, and else 0, a byte that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc RealFont
    movea.l [a7]+,a1
    move.w [a7]+,d2
    bne HasSize
    tst.w [a7]
    bne UseDefault
    move.w [SysFontSize].w,d2
    bne HasSize
    UseDefault:
    moveq #0,d2
    move.b [DefaultFontSize].w,d2
    bne HasSize
    moveq #12,d2
    HasSize:
    move.w [a7]+,d1
    clr.w [a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    bsr GetFamily
    beq NoFamily
    movea.l [a0],a0
    lea [FontFamily::FONTS,a0],a0
    move.w [a0]+,d0
    bmi Done
    NextFont:
    cmp.w [a0],d2
    beq Yes
    blt Done
    addq.w #FAMILY_FONT_BYTES,a0
    dbf d0,NextFont
    bra Done
    NoFamily:
    cmpi.w #FAMILY_ONLY_FONT,d1
    bcc Done
    asl.w #7,d1
    andi.w #$007F,d2
    or.w d2,d1
    bsr.w FindFontResource
    beq Done
    Yes:
    addq.b #1,[a7]
    Done:
    jmp [a1]
.endproc

;; Finds a resource by its name, in the ROM too, without loading it.
;; In: d0 = its type, d1 = its name
;; Out: d0 = a handle to it, or 0, zero = set for 0
;; Keeps: d1-d7, a1-a7
.proc FindNamed
    subq.w #4,a7
    move.l d0,-[a7]
    move.l d1,-[a7]
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Trap GetNamedResource
    move.l [a7]+,d0
    rts
.endproc

;; Gets a font's number: the GetFNum trap.
;; In: 4(a7) = where the number goes, a word, 0 if there is no such font, 8(a7) = the name, a text with its length first
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc GetFNum
    move.l [8,a7],d1
    move.l [a7]+,[4,a7]
    movea.l [a7]+,a1
    move.l #FAMILY_RESOURCE,d0
    bsr FindNamed
    bne IsFamily
    move.l #FONT_RESOURCE,d0
    bsr FindNamed
    bne IsFont
    clr.w [a1]
    bra Done
    IsFamily:
    st d1
    bra GetNumber
    IsFont:
    sf d1
    GetNumber:
    move.l d0,-[a7]
    move.l a1,-[a7]
    clr.l -[a7]
    clr.l -[a7]
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Trap GetResInfo
    tst.b d1
    bne Done
    move.w [a1],d0
    lsr.w #7,d0 ; without the size
    move.w d0,[a1]
    Done:
    rts
.endproc

;; Keeps the last font in memory, or lets its memory be taken: the SetFontLock trap.
;; In: 4(a7) = not 0 to keep it, a byte
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc SetFontLock
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    movea.l [a7]+,a1
    tst.b [a7]+
    beq Release
    move.l a0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap LoadResource
    Trap HNoPurge
    bclr #PURGEABLE_BIT,[FamilyState].w
    bra Done
    Release:
    Trap HPurge
    bset #PURGEABLE_BIT,[FamilyState].w
    Done:
    jmp [a1]
.endproc

;; Says if fonts are scaled: the SetFScaleDisable trap.
;; In: 4(a7) = not 0 to scale only as QuickDraw does it quickly, and to space the letters as if they were scaled, a byte
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc SetFScaleDisable
    movea.l [a7]+,a0
    move.b [a7]+,[FScaleDisable].w

    ; No table of widths holds any more.
    ForgetTables:
    move.l [MinusOne].w,[LastExtraSpace].w
    jmp [a0]
.endproc

;; Says if the letters' widths have fractions: what the SetFractEnable trap, $A814, is for. But <PackedTraps> has no
;; routine for that trap, so nothing gets here until a System sets it, as 4.1 does.
;; In: 4(a7) = not 0 for the font's own fractional widths, and 0 for whole ones, a byte
;; Out: a7 = after it
;; Keeps: d0-d7, a1-a6
.proc SetFractEnable
    movea.l [a7]+,a0
    move.b [a7]+,[FractEnable].w
    bra SetFScaleDisable::ForgetTables
.endproc

;; Gets the measures of the current port's font, as fixed-point numbers: the FontMetrics trap.
;; In: 4(a7) = where the <FontMetricsRecord> goes, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc FontMetrics
    ; Measuring a character looks up the font.
    subq.w #2,a7
    move.w #' ',-[a7]
    Trap CharWidth
    addq.w #2,a7
    move.l a2,-[a7]
    movea.l [8,a7],a2
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a1
    movea.l [a1],a1
    lea [FontRecord::ASCENT,a1],a0
    pea [FontRecord::WIDEST,a1]
    bsr SetHeight
    bsr SetHeight
    bsr SetHeight
    movea.l [a7]+,a0
    move.l [AcrossFactor].w,d1
    lea [LastFontAnswer + FontAnswer::NUMERATORS + Point::ACROSS].w,a1
    bsr SetMeasure
    movea.l [WidthTabHandle].w,a0
    move.l a0,[a2]

    ; A shadow makes the letters higher, and any style wider.
    movea.l [8,a7],a2
    moveq #0,d0
    move.b [LastFontAnswer + FontAnswer::SHADOW].w,d0
    beq HasHeights
    addq.w #1,[a2]
    add.w d0,[FontMetricsRecord::DESCENT,a2]
    HasHeights:
    movea.l [a0],a0
    move.l [WidthTable::STYLE_EXTRA,a0],d0
    add.l d0,[FontMetricsRecord::WIDEST,a2]
    movea.l [a7]+,a2
    move.l [a7]+,[a7]
    rts

    ; Puts the word at A0 in the record at A2, times the scale.
    SetHeight:
    move.l [DownFactor].w,d1
    lea [LastFontAnswer + FontAnswer::NUMERATORS].w,a1

    ; The same with the factor in D1 and the answer's scale at A1.
    SetMeasure:
    move.w [a0]+,d0
    move.l a0,-[a7]
    tst.b [FScaleDisable].w
    bne HasFactor
    move.l [SearchFamily::One,pc],d1
    HasFactor:
    subq.w #4,a7
    move.l d1,-[a7]
    subq.w #4,a7
    clr.w -[a7]
    move.w d0,-[a7]
    subq.w #4,a7
    move.w [a1],-[a7]
    move.w [FontAnswer::DENOMINATORS - FontAnswer::NUMERATORS,a1],-[a7]
    Trap FixRatio
    Trap FixMul
    Trap FixMul
    move.l [a7]+,[a2]+
    movea.l [a7]+,a0
    rts
.endproc

;; Adds a table to a font that says, for each character, which line of its image is the first with a black point, and
;; how many lines there are to the last: a byte for each. It makes drawing quicker. If the font has one, or there is no
;; memory, this does nothing.
;; In: a0 = a handle to the <FontRecord>
;; Out: d0 = the error, a word, if there was no memory
;; Keeps: d3-d7, a2-a7
.proc MakeHeights
    movem.l d3-d7/a2-a5,-[a7]
    movea.l a0,a3
    Trap GetMaskTable
    movea.l a0,a5 ; <BitsBefore>, and <BitsFrom> 32 bytes on
    movea.l [a3],a1
    move.w [a1]+,d0
    lsr.w #1,d0 ; <FONT_HEIGHTS_BIT>
    bcs Done
    move.w [a1]+,d0
    moveq #0,d5
    move.w [a1],d5

    ; D5 is the bytes of a table with a word for each character and two more. D1 is where the one of the characters'
    ; columns is, D2 the new one, and D0 its end.
    sub.w d0,d5
    addq.w #3,d5
    add.w d5,d5
    movea.l [a3],a1
    moveq #0,d0
    move.w [FontRecord::WIDTHS,a1],d0
    addq.l #8,d0
    add.l d0,d0
    move.l d0,d1
    sub.l d5,d1
    add.l d5,d0
    move.l d0,d2
    add.l d5,d0
    btst #FONT_WIDTHS_BIT,[FontRecord::TYPE + 1,a1]
    beq HasSizes
    add.l d5,d0
    add.l d5,d2
    HasSizes:
    movea.l a3,a0
    Trap SetHandleSize
    beq HasRoom
    Done:
    movem.l [a7]+,d3-d7/a2-a5
    rts
    HasRoom:
    movea.l [a3],a2
    ori.w #1 << FONT_HEIGHTS_BIT,[a2]
    move.w [FontRecord::HEIGHT,a2],d3
    adda.l d1,a2
    movea.l [a3],a4
    adda.l d2,a4
    subq.w #2,d5

    ; D7 is the character's first column, and D6 how many columns there are left. An empty one gets 0. By a
    ; mistake, so does a wide one if any of the parts that it is looked at in is empty.
    NextCharacter:
    move.w #$FF00,[a4]
    move.w [a2]+,d7
    move.w [a2],d6
    sub.w d7,d6
    beq Empty

    ; The columns of a word, and if there are more, up to 16 of the next one, with a mask for them in D0.
    NextPart:
    move.w d7,d2
    move.w d7,d0
    lsr.w #4,d0
    add.w d0,d0
    movea.l [a3],a1
    adda.w #FontRecord::IMAGE,a1
    adda.w d0,a1
    andi.w #$000F,d2
    move.w d2,d1
    add.w d1,d1
    moveq #0,d0
    move.w [BitsFrom - BitsBefore,a5,d1.w],d0
    swap d0
    moveq #$10,d4
    move.w d4,d1
    sub.w d2,d1
    add.w d1,d7
    sub.w d1,d6
    beq HasMask
    bpl MoreColumns
    move.w d6,d1
    add.w d4,d1
    add.w d1,d1
    move.l [0,a5,d1.w],d2
    and.l d2,d0
    bra HasMask
    MoreColumns:
    move.w d6,d1
    cmp.w d4,d1
    ble HasEnd
    move.w d4,d1
    HasEnd:
    add.w d1,d1
    move.w [0,a5,d1.w],d2
    or.w d2,d0
    sub.w d4,d6
    add.w d4,d7

    ; Down from the first line to one with a black point, D4.
    HasMask:
    move.l a1,-[a7]
    move.w d3,d1
    subq.w #1,d1
    movea.l [a3],a0
    movea.w [FontRecord::ROW_WORDS,a0],a0
    adda.w a0,a0
    moveq #0,d4
    NextLine:
    move.l [a1],d2
    and.l d0,d2
    bne HasFirst
    addq.w #1,d4
    adda.w a0,a1
    dbf d1,NextLine
    addq.l #4,a7
    moveq #0,d6
    Empty:
    clr.w [a4]+
    bra PartDone
    HasFirst:
    cmp.b [a4],d4
    bcc FindLast
    move.b d4,[a4]

    ; And up from the last line.
    FindLast:
    movea.l [a7]+,a1
    move.w d3,d2
    subq.w #1,d2
    move.w a0,d4
    mulu d4,d2
    adda.l d2,a1
    move.w d3,d4
    move.w d3,d1
    subq.w #1,d1
    NextLineUp:
    move.l [a1],d2
    and.l d0,d2
    bne HasLast
    subq.w #1,d4
    suba.w a0,a1
    dbf d1,NextLineUp
    bra Empty
    HasLast:
    addq.l #1,a4
    cmp.b [a4]+,d4
    bcs PartDone
    move.b d4,[-1,a4]
    PartDone:
    subq.l #2,a4
    tst.w d6
    bgt.w NextPart
    move.b [a4]+,d0
    sub.b d0,[a4]+
    subq.w #2,d5
    bgt.w NextCharacter
    bra.w Done
.endproc
