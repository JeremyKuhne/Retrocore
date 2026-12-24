; retrocore: style=strict
;; Macintosh Plus ROM: the Font Manager's calls for programs ($40F0C0-$40F455)
;;
;; The calls that find a font by its name or its number, that keep the last one in memory, and that change how fonts are
;; scaled. *Inside Macintosh*, Volumes III (INSIDEMAC3) and IV (INSIDEMAC4), list them.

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

;; The frame and the parameters of <GetFNum>, from A6.
.enum FontNumberFrame
    ;; The number of the font's resource: a word.
    RESOURCE = -4
    ;; Its type.
    TYPE = -8
    ;; Its name, which must have room.
    FOUND_NAME = -270
    LOCALS = -270
    ;; Where the number goes: a word.
    NUMBER = 8
    ;; The name to look for.
    NAME = 12
.endenum

;; Gets a font's name: the GetFontName trap.
;; In: 4(a7) = where the name goes, a text with its length first, 8(a7) = the font's number, a word
;; Out: a7 = after the two; the name is empty if there is no such font
;; Keeps: d3-d7, a2-a6
.proc GetFontName
    move.l d3,-[a7]
    move.w [12,a7],d3
    move.w #FIND_IN_ROM,[RomMapInsert].w
    bsr GetFamily::FindFamily
    bne HasFont
    cmpi.w #FAMILY_ONLY_FONT,d3
    bcc NotFound
    asl.w #7,d3 ; the name is on a font without a size
    bsr.w GetFont::FindOnly
    beq NotFound
    HasFont:
    move.l d0,-[a7]
    pea [Scratch8].w
    move.l [a7],-[a7]
    move.l [20,a7],-[a7]
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Trap GetResInfo

    ; The family wasn't loaded, so <LastFOND> isn't to be used.
    Done:
    moveq #-1,d3
    move.w d3,[LastFamily].w
    clr.l [LastFOND].w
    move.l [a7]+,d3
    movea.l [a7]+,a0
    addq.w #6,a7
    jmp [a0]
    NotFound:
    movea.l [8,a7],a0
    clr.w [a0]
    bra Done
.endproc

;; Loads a font family, in the ROM too, as <LastFOND>.
;; In: d3 = the font's number, a word
;; Out: d0 = a handle to the <FontFamily>, or 0, zero = set for 0, d3 = <ApFontID> for <APPLICATION_FONT>
;; Keeps: d3-d7, a2-a6
.proc GetFamily
    move.w #LOOK_IN_ROM,[RomMapInsert].w

    ; The same with <RomMapInsert> set by the caller.
    FindFamily:
    cmpi.w #APPLICATION_FONT,d3
    bne HasNumber
    move.w [ApFontID].w,d3
    HasNumber:
    cmp.w [LastFamily].w,d3
    beq Return
    subq.w #4,a7
    move.l #FAMILY_RESOURCE,-[a7]
    move.w d3,-[a7]
    Trap GetResource

    ; The last family gets its master pointer's flags back, which <LastFOND> has in its first byte.
    move.l [LastFOND].w,d1
    beq Released
    movea.l d1,a0
    move.b [LastFOND].w,[a0]
    Released:
    move.l [a7]+,d0
    movea.l d0,a0
    beq SetFamily
    movea.l [a0],a0
    move.b [a0],[WidthListHand].w ; its flags, with <WidthListHand>, for <SwapFont>

    ; This one can't be purged as long as it is in use.
    movea.l d0,a0
    move.b [a0],d1
    bclr #PURGEABLE_BIT,[a0]
    rol.l #8,d0
    move.b d1,d0
    ror.l #8,d0
    SetFamily:
    move.w d3,[LastFamily].w
    move.l d0,[LastFOND].w
    Return:
    move.l [LastFOND].w,d0
    and.l [Lo3Bytes].w,d0
    rts
.endproc

;; Gets a font's number: the GetFNum trap.
;; In: 4(a7) = where the number goes, a word, 0 if there is no such font, 8(a7) = the name, a text with its length first
;; Out: a7 = after the two
;; Keeps: d3-d7, a2-a6
.proc GetFNum
    link a6,#FontNumberFrame::LOCALS
    move.l d3,-[a7]
    st d3
    subq.w #4,a7
    move.l #FAMILY_RESOURCE,-[a7]
    move.l [FontNumberFrame::NAME,a6],-[a7]
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Trap GetNamedResource
    move.l [a7]+,d0
    bne HasFont
    moveq #0,d3
    subq.w #4,a7
    move.l #FONT_RESOURCE,-[a7]
    move.l [FontNumberFrame::NAME,a6],-[a7]
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Trap GetNamedResource
    move.l [a7]+,d0
    beq NotFound
    HasFont:
    move.l d0,-[a7]
    pea [FontNumberFrame::RESOURCE,a6]
    pea [FontNumberFrame::TYPE,a6]
    pea [FontNumberFrame::FOUND_NAME,a6]
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Trap GetResInfo
    movea.l [FontNumberFrame::NUMBER,a6],a0
    move.w [FontNumberFrame::RESOURCE,a6],d0
    tst.b d3
    bne SetNumber
    lsr.w #7,d0 ; without the size
    SetNumber:
    move.w d0,[a0]
    Done:
    move.l [a7]+,d3
    unlk a6
    movea.l [a7]+,a0
    addq.w #8,a7
    jmp [a0]
    NotFound:
    movea.l [FontNumberFrame::NUMBER,a6],a0
    clr.w [a0]
    bra Done
.endproc

;; Keeps the last font in memory, or lets its memory be taken: the SetFontLock trap.
;; In: 4(a7) = not 0 to keep it, a byte
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc SetFontLock
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a1
    tst.b [4,a7]
    bne Keep
    bset #PURGEABLE_BIT,[a1]
    tst.l [LastFOND].w
    beq Done
    bset #PURGEABLE_BIT,[LastFOND].w
    Done:
    movea.l [a7]+,a0
    addq.w #2,a7
    jmp [a0]
    Keep:
    move.l a1,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap LoadResource
    bclr #PURGEABLE_BIT,[a1]
    bclr #PURGEABLE_BIT,[LastFOND].w
    bra Done
.endproc

;; Finds if there is a font of a size, which needs no scaling: the RealFont trap.
;; In: 4(a7) = the size, a word, 6(a7) = the font's number, a word
;; Out: a7 = after the two, (a7) = 1 if there is one, and else 0, a byte that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc RealFont
    clr.w [8,a7]
    move.l d3,-[a7]
    move.w [10,a7],d3
    bsr.w GetFamily
    bne CheckFamily
    cmpi.w #FAMILY_ONLY_FONT,d3
    bcc Done
    asl.w #7,d3
    move.w [8,a7],d1
    andi.w #$007F,d1
    beq Done
    or.w d1,d3
    bsr.w GetFont::FindOnly
    beq Done
    Yes:
    addq.b #1,[12,a7]
    Done:
    move.l [a7]+,d3
    move.l [a7]+,[a7]
    rts
    CheckFamily:
    movea.l d0,a0
    movea.l [a0],a0
    lea [FontFamily::FONTS,a0],a0
    move.w [a0]+,d2
    bmi Done
    move.w [8,a7],d1
    NextFont:
    cmp.w [a0],d1
    beq Yes
    blt Done
    addq.w #FAMILY_FONT_BYTES,a0
    dbf d2,NextFont
    bra Done
.endproc

;; Says if fonts are scaled: the SetFScaleDisable trap.
;; In: 4(a7) = not 0 to scale only as QuickDraw does it quickly, and to space the letters as if they were scaled, a byte
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc SetFScaleDisable
    movea.l [a7]+,a0
    move.b [a7]+,[FScaleDisable].w
    move.w #-1,[LastFontRequest].w
    move.l a0,-[a7]
    bsr.w ForgetWidths
    rts
.endproc

;; Gets the measures of the current port's font, as fixed-point numbers: the FontMetrics trap.
;;
;; The heights and the widest letter of a font that has to be enlarged come out too small, and of one that has to be
;; made smaller too large: it divides by the scale. System 4.1 has a routine of its own instead.
;; In: 4(a7) = where the <FontMetricsRecord> goes, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after it
;; Keeps: d3-d7, a2-a6
.proc FontMetrics
    ; Measuring a character looks up the font.
    subq.w #2,a7
    move.w #' ',-[a7]
    Trap CharWidth
    addq.w #2,a7
    movem.l a2-a3,-[a7]
    movea.l [12,a7],a2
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
    move.l [WidthTabHandle].w,[a2]

    ; A shadow makes the letters higher, and any style wider.
    movea.l [12,a7],a2
    moveq #0,d0
    move.b [LastFontAnswer + FontAnswer::SHADOW].w,d0
    beq HasHeights
    addq.w #1,[a2]
    add.w d0,[FontMetricsRecord::DESCENT,a2]
    HasHeights:
    movea.l [WidthPtr].w,a0
    move.l [WidthTable::STYLE_EXTRA,a0],d0
    add.l d0,[FontMetricsRecord::WIDEST,a2]
    movem.l [a7]+,a2-a3
    move.l [a7]+,[a7]
    rts

    ; Puts the word at A0 in the record at A2, divided by the scale.
    SetHeight:
    move.l [DownFactor].w,d1
    lea [LastFontAnswer + FontAnswer::NUMERATORS].w,a1

    ; The same with the factor in D1 and the answer's scale at A1. <GetFontInfo> multiplies by it, as it should be.
    SetMeasure:
    move.w [a0]+,d0
    move.l a0,-[a7]
    tst.b [FScaleDisable].w
    bne HasFactor
    move.l [EnlargeByte::One,pc],d1
    HasFactor:
    subq.w #4,a7
    move.l d1,-[a7]
    subq.w #4,a7
    clr.w -[a7]
    move.w d0,-[a7]
    subq.w #4,a7
    move.w [FontAnswer::DENOMINATORS - FontAnswer::NUMERATORS,a1],-[a7]
    move.w [a1],-[a7]
    bsr.w DivideWords
    bsr.w MultiplyFixed
    bsr.w MultiplyFixed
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
    movem.l d3-d7/a2-a4,-[a7]
    movea.l a0,a3
    movea.l [a3],a1
    move.w [a1]+,d0
    lsr.w #1,d0 ; <FONT_HEIGHTS_BIT>
    bcs Done
    move.w [a1]+,d0
    move.w [a1],d5

    ; D5 is the bytes of a table with a word for each character and two more. D1 is where the one of the characters'
    ; columns is, D2 the new one, and D0 its end.
    sub.w d0,d5
    addq.w #3,d5
    add.w d5,d5
    ext.l d5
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
    Trap SetHandleSize
    beq HasRoom
    Done:
    movem.l [a7]+,d3-d7/a2-a4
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
    beq.w Empty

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
    move.w [ColumnMasks,pc,d1.w],d0
    swap d0
    moveq #$10,d1
    sub.w d2,d1
    add.w d1,d7
    sub.w d1,d6
    beq HasMask
    bpl MoreColumns
    move.w d6,d1
    addi.w #$0010,d1
    add.w d1,d1
    move.l [ColumnMasks,pc,d1.w],d2
    not.l d2
    and.l d2,d0
    bra HasMask

    ;; The bits from a column on, for the columns 0 to 16.
    ColumnMasks:
    .dbyt $FFFF, $7FFF, $3FFF, $1FFF, $0FFF, $07FF, $03FF, $01FF
    .dbyt $00FF, $007F, $003F, $001F, $000F, $0007, $0003, $0001
    .dbyt $0000
    MoreColumns:
    moveq #$10,d4
    move.w d6,d1
    cmp.w d4,d1
    ble HasEnd
    move.w d4,d1
    HasEnd:
    add.w d1,d1
    move.w [ColumnMasks,pc,d1.w],d2
    not.w d2
    or.w d2,d0
    sub.w d4,d6
    add.w d4,d7

    ; Down from the first line to one with a black point, D4.
    HasMask:
    move.l a1,-[a7]
    move.w d3,d1
    subq.w #1,d1
    moveq #0,d4
    movea.l [a3],a0
    movea.w [FontRecord::ROW_WORDS,a0],a0
    adda.w a0,a0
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
    bcc.w FindLast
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
    sub.b [a4]+,d4
    cmp.b [a4]+,d4
    ble PartDone
    move.b d4,[-1,a4]
    PartDone:
    subq.l #2,a4
    tst.w d6
    bgt.w NextPart
    addq.l #2,a4
    subq.w #2,d5
    bgt.w NextCharacter
    bra.w Done
.endproc
