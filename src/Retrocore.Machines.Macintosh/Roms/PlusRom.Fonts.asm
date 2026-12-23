; retrocore: style=strict
;; Macintosh Plus ROM: the Font Manager's work for QuickDraw ($40E5E4-$40ECB5)
;;
;; QuickDraw asks <FMSwapFont> for a font whenever it draws or measures text. That finds the font that fits best, and
;; makes a table of the characters' widths. With more than 128 KB of memory, it keeps up to 12 such tables, to find a
;; font quickly that was in use before. *Inside Macintosh*, Volumes III (INSIDEMAC3) and IV (INSIDEMAC4), describe the
;; calls and the tables.

;; The most <WidthTable>s that are kept, apart from the one in use.
KEPT_WIDTH_TABLES = 12

;; The bytes of a <WidthTable> that the ROM uses.
WIDTH_TABLE_BYTES = 1070

;; The characters that a <WidthTable> has.
FONT_CHARACTERS = 256

;; A type of resource, 'FONT': a font.
FONT_RESOURCE = 'F' << 24 | 'O' << 16 | 'N' << 8 | 'T'

;; A type of resource, 'NFNT': a font of a family.
FAMILY_FONT_RESOURCE = 'N' << 24 | 'F' << 16 | 'N' << 8 | 'T'

;; A type of resource, 'FOND': a <FontFamily>.
FAMILY_RESOURCE = 'F' << 24 | 'O' << 16 | 'N' << 8 | 'D'

;; What <RomMapInsert> and the byte after it are set to to find a resource, in the ROM too, without loading it.
FIND_IN_ROM = $FF00

;; The number of the application's font: a place holder for <ApFontID>.
;; Also: applFont (INSIDEMAC3)
APPLICATION_FONT = 1

;; The numbers from here on don't fit in the number of a 'FONT' resource.
FAMILY_ONLY_FONT = $0200

;; The call of a device's driver for its fonts: to get its <FontDevice>, or to tell it of a <FontRequest>.
;; Also: fMgrCtl1 (INSIDEMAC3)
FONT_DEVICE_CALL = 8

;; The dots to an inch that a font's size is for.
FONT_DOTS_PER_INCH = 80

;; One, as a fixed-point number.
FIXED_ONE = $00010000

;; One, as a fixed-point word with 8 bits of fraction.
FACTOR_ONE = $0100

;; The bit of <FontRecord::TYPE> for a table of the characters' heights.
FONT_HEIGHTS_BIT = 0

;; The bit of <FontRecord::TYPE> for a table of their fractional widths.
FONT_WIDTHS_BIT = 1

;; The bit of the first byte of <FontFamily::FLAGS> that has the family's own extra widths for styles used without
;; <FractEnable> too, though rounded.
ALWAYS_FRACTIONAL_BIT = 4

;; The bit there that has whole widths for styles in any case.
WHOLE_STYLES_BIT = 5

;; The bit there that says not to use the family's widths.
NO_FAMILY_WIDTHS_BIT = 6

;; The bit of a master pointer that lets a block be purged.
PURGEABLE_BIT = 6

;; Sets up the Font Manager: the InitFonts trap.
;; Keeps: d3-d7, a2-a6
.proc InitFonts
    move.l d3,-[a7]
    clr.w [LastFontAnswer].w
    moveq #-1,d0
    move.w d0,[LastFontRequest].w
    clr.l [LastFOND].w
    move.w d0,[LastFamily].w
    bsr.w UseScreenFonts
    clr.w [LastFontRequest + FontRequest::DEVICE].w
    clr.b [FScaleDisable].w
    move.w [SPFont].w,[ApFontID].w
    addq.w #1,[ApFontID].w
    moveq #$0C,d0 ; and <FontAsked> is 0
    move.w d0,[FontAsked].w

    ; The system's font: the family times 128, and the size.
    move.w [SysFontFam].w,d3
    asl.w #7,d3
    move.w [SysFontSize].w,d1
    bne HasSize ; a size of the system's own
    move.w d0,d1
    HasSize:
    or.w d1,d3
    bsr.w GetFont
    bne HasFont
    moveq #$0C,d3
    bsr.w GetFont
    HasFont:
    move.l a0,[ROMFont0].w
    move.l [a7]+,d3

    ; The tables of widths stay in the system's heap when another program starts.
    clr.b [FractEnable].w
    move.l [WidthTabHandle].w,d0
    bne HasTables
    move.l #WIDTH_TABLE_BYTES,d0
    Trap NewHandle, IN_SYSTEM
    bne NoMemory
    move.l a0,[WidthTabHandle].w
    clr.l [WidthListHand].w
    cmpi.w #2,[MemTop].w
    bls HasTables ; 128 KB or less
    moveq #4 * KEPT_WIDTH_TABLES,d0
    Trap NewHandle, IN_SYSTEM | CLEAR
    bne HasTables
    move.l a0,[WidthListHand].w
    HasTables:
    bsr ForgetWidths

    ; QuickDraw can call <SwapFont> itself, but not if the trap has been patched.
    move.w #Traps::FMSwapFont & $01FF,d0
    Trap GetTrapAddress
    lea [FMSwapFont,pc],a1
    cmpa.l a1,a0
    bne HasRoutine
    lea [SwapFont,pc],a0
    HasRoutine:
    move.l a0,[SwapFontRoutine].w
    rts
    NoMemory:
    moveq #OUT_OF_MEMORY_ERROR,d0
    Trap SysError
.endproc

;; Marks all <WidthTable>s as not valid.
;; Out: d2 = -1
;; Keeps: d3-d7, a2-a6
.proc ForgetWidths
    moveq #-1,d2
    move.l d2,[LastExtraSpace].w
    move.l [WidthListHand].w,d0
    and.l [Lo3Bytes].w,d0
    beq MarkCurrent
    movea.l d0,a0
    movea.l [a0],a0
    moveq #KEPT_WIDTH_TABLES - 1,d1
    NextTable:
    move.l [a0]+,d0
    beq MarkCurrent
    movea.l d0,a1
    move.l [a1],d0
    beq CountTable ; its memory was taken
    movea.l d0,a1
    move.l d2,[WidthTable::FONT,a1]
    move.w d2,[WidthTable::FAMILY,a1]
    CountTable:
    dbf d1,NextTable
    MarkCurrent:
    movea.l [WidthTabHandle].w,a0
    movea.l [a0],a0
    move.l d2,[WidthTable::FONT,a0]
    move.w d2,[WidthTable::FAMILY,a0]
    rts
.endproc

;; Gets the font for a text: the FMSwapFont trap. <SwapFontRoutine> does it.
;; In: 4(a7) = a <FontRequest>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the request's address, (a7) = the <FontAnswer>, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc FMSwapFont
    move.l [SwapFontRoutine].w,-[a7]
    rts
.endproc

;; Gets the font for a text, and the <WidthTable> for it, <WidthPtr>.
;; In: 4(a7) = a <FontRequest>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the request's address, (a7) = <LastFontAnswer>, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc SwapFont
    lea [LastFontAnswer].w,a0
    move.l a0,[8,a7]
    Again:
    movea.l [WidthTabHandle].w,a0
    move.l [a0],[WidthPtr].w
    movea.l [4,a7],a0

    ; Is it the last request again?
    lea [LastFontRequest].w,a1
    cmpm.l [a0]+,[a1]+
    bne Find
    cmpm.l [a0]+,[a1]+
    bne Find
    cmpm.l [a0]+,[a1]+
    bne Find
    cmpm.l [a0]+,[a1]+
    bne Find
    movea.l [a5],a0
    movea.l [a0],a0

    ; Only the width of a space can be another, which is the port's.
    move.l [LastExtraSpace].w,d0
    cmp.l [DrawingPort::SPACE_EXTRA,a0],d0
    beq CheckFont
    addq.l #1,d0
    beq Find
    move.l [4,a7],d0
    movem.l d3-d7/a3-a4,-[a7]
    movea.l d0,a3
    bra.w SetSpace
    Find:
    movem.l a3-a4,-[a7]
    movea.l [12,a7],a3
    bra.w FindTable

    ; The font must be in memory.
    CheckFont:
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    tst.b [a0]
    bne Done
    tst.l [a0]
    bne Find
    move.l a0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap LoadResource
    tst.w [ResErr].w
    bne NoFont
    bsr.w MakeHeights
    bra Done

    ; It can't be loaded: takes the system's font.
    NoFont:
    moveq #FONT_REQUEST_BYTES,d0
    suba.l d0,a7
    movea.l a7,a1
    lea [LastFontRequest].w,a0
    Trap BlockMove
    clr.w [a7]
    move.l a7,-[a7]
    bsr Again
    adda.w #FONT_REQUEST_BYTES,a7
    Done:
    movea.l [a7]+,a0
    addq.w #4,a7
    jmp [a0]

    ; What the style needs of the device: three bytes for each of its bits, which byte of the answer to add to, how
    ; much, and how much wider the letters get.
    MakeStyle:
    move.b [LastFontAnswer + FontAnswer::STYLE_LEFT].w,d1
    lea [LastFontAnswer + FontAnswer::BOLD].w,a0
    clr.l [a0]+
    clr.w [a0]+
    clr.b [a0]+
    tst.b d1
    beq MakeWidths
    moveq #0,d2
    lea [FontDeviceTable + FontDevice::STYLES].w,a1
    moveq #7 - 1,d0
    lea [LastFontAnswer + FontAnswer::BOLD].w,a0
    NextStyle:
    move.b [a1]+,d2
    move.b [a1]+,d3
    move.b [a1]+,d4
    lsr.w #1,d1
    bcc CountStyle
    add.b d3,[0,a0,d2.w]
    add.b d4,[LastFontAnswer + FontAnswer::EXTRA].w
    CountStyle:
    dbf d0,NextStyle
    btst #TextStyle::UNDERLINE,[FontRequest::STYLE,a3]
    beq MakeWidths
    lea [LastFontAnswer + FontAnswer::UNDERLINE_OFFSET].w,a0
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+

    ; The widths. D6 is what the style makes each letter wider, a fixed-point number.
    MakeWidths:
    movea.l [WidthTabHandle].w,a0
    movea.l [a0],a0
    move.l a0,[WidthPtr].w
    move.l [LastFOND].w,d0
    beq UseWholeExtra
    tst.b [Variable0BB3].w
    bne CheckFamily
    tst.w [FontRequest::DEVICE,a3]
    bne UseWholeExtra
    CheckFamily:
    btst #ALWAYS_FRACTIONAL_BIT,[WidthListHand].w
    bne CheckStyles
    tst.b [FractEnable].w
    beq UseWholeExtra
    CheckStyles:
    btst #WHOLE_STYLES_BIT,[WidthListHand].w
    beq.w MakeExtra
    UseWholeExtra:
    moveq #0,d6
    move.b [LastFontAnswer + FontAnswer::EXTRA].w,d6
    ext.w d6
    swap d6

    ; Is it the same font as the table's, and only the style is another?
    HasExtra:
    move.w [FontRequest::SIZE,a3],d1
    lea [WidthTable::FONT,a0],a1
    move.l [LastFontAnswer + FontAnswer::FONT].w,d0
    cmp.l [a1],d0
    bne NewWidths
    cmp.w [WidthTable::SIZE,a0],d1
    beq.w OtherStyle
    NewWidths:
    move.l d0,[a1]+
    clr.l [a1]+
    move.l d6,[a1]
    adda.w #WidthTable::FAMILY_FOUND - WidthTable::STYLE_EXTRA,a1
    move.w [LastFamily].w,[a1]+
    move.l [LastFOND].w,[a1]
    movea.l d0,a0
    bsr.w LoadFont
    movea.l a0,a1
    movem.w [a0],d2-d4

    ; D5 is the size of the font's table of offsets and widths, a word for each character and two more. D7 is the width
    ; of its missing symbol, the one before the last, for the characters that the font doesn't have.
    move.w d4,d5
    sub.w d3,d5
    move.w d5,d1
    addq.w #3,d5
    add.w d5,d5
    ext.l d5
    moveq #0,d0
    move.w [FontRecord::WIDTHS,a0],d0
    addq.l #8,d0
    add.l d0,d0
    adda.l d0,a1
    moveq #0,d7
    tst.b [FractEnable].w
    beq WholeMissing
    btst #FONT_WIDTHS_BIT,d2
    bne FontMissing
    btst #NO_FAMILY_WIDTHS_BIT,[WidthListHand].w
    bne WholeMissing
    move.l a4,d0
    beq WholeMissing
    movea.l [LastFOND].w,a1
    movea.l [a1],a1
    adda.l a4,a1
    bra.w FamilyMissing
    WholeMissing:
    move.b [-3,a1,d5.w],d7
    swap d7
    bra HasMissing
    FontMissing:
    adda.l d5,a1
    move.w [-4,a1,d5.w],d7
    asl.l #8,d7

    ; D5 says if the widths have to be enlarged.
    HasMissing:
    cmpi.l #FIXED_ONE,[AcrossFactor].w
    sne d5
    and.b [FScaleDisable].w,d5
    add.l d6,d7
    move.l d7,d0
    bsr.w Enlarge
    move.l d0,d7
    movea.l [WidthPtr].w,a0
    bra CountBefore
    NextBefore:
    move.l d7,[a0]+
    CountBefore:
    dbf d3,NextBefore
    clr.b [FractionalWidths].w
    tst.b [FractEnable].w
    beq NextWhole
    btst #FONT_WIDTHS_BIT,d2
    bne NextFractional
    btst #NO_FAMILY_WIDTHS_BIT,[WidthListHand].w
    bne NextWhole
    move.l a4,d0
    bne.w UseFamily

    ; Whole widths: the low byte of a character's word, or -1 in the word for one that isn't there.
    NextWhole:
    moveq #0,d0
    move.w [a1]+,d3
    bpl HasWhole
    move.l d7,d0
    bra SetWhole
    HasWhole:
    move.b d3,d0
    swap d0
    add.l d6,d0
    bsr Enlarge
    SetWhole:
    move.l d0,[a0]+
    dbf d1,NextWhole
    SetAfter:
    subi.w #FONT_CHARACTERS - 1,d4
    beq SetSpace
    neg.w d4
    subq.w #1,d4
    NextAfter:
    move.l d7,[a0]+
    dbf d4,NextAfter
    SetSpace:
    movea.l [WidthPtr].w,a1
    adda.w #WidthTable::SPACE_EXTRA + 4,a1
    bra.w AddSpace

    ; The font's fractional widths: words with 8 bits of fraction.
    NextFractional:
    moveq #0,d0
    move.w [a1]+,d3
    cmpi.w #-1,d3
    bne HasFractional
    move.l d7,d0
    bra SetFractional
    HasFractional:
    move.w d3,d0
    asl.l #8,d0
    add.l d6,d0
    bsr Enlarge
    SetFractional:
    move.l d0,[a0]+
    dbf d1,NextFractional
    st [FractionalWidths].w
    bra SetAfter

    ; Enlarges the width in D0, if D5 says so.
    Enlarge:
    tst.b d5
    beq Enlarged
    movem.l d0-d1/a0-a1,-[a7]
    move.l d0,-[a7]
    move.l [AcrossFactor].w,-[a7]
    bsr.w MultiplyFixed
    movem.l [a7]+,d0-d1/a0-a1
    Enlarged:
    rts

    ; The family's widths: words with 12 bits of fraction, for a size of 1.
    UseFamily:
    move.l a0,-[a7]
    movea.l [WidthPtr].w,a0
    move.w [WidthTable::SIZE_FOUND,a0],d0
    movea.l [a7]+,a0
    move.w d0,-[a7]
    NextOfFamily:
    moveq #0,d0
    move.w [a1]+,d3
    cmpi.w #-1,d3
    bne HasOfFamily
    move.l d7,d0
    bra SetOfFamily
    HasOfFamily:
    move.w d3,d0
    mulu [a7],d0
    asl.l #4,d0
    add.l d6,d0
    bsr Enlarge
    SetOfFamily:
    move.l d0,[a0]+
    dbf d1,NextOfFamily
    addq.w #2,a7
    st [FractionalWidths].w
    bra.w SetAfter

    ; Gets the requested size in D0, or the usual one: for the system's font its own, if it has one.
    GetSize:
    move.w [FontRequest::SIZE,a3],d0
    bne HasSize
    tst.w [a3]
    bne UseDefault
    move.w [SysFontSize].w,d0
    bne HasSize
    UseDefault:
    move.b [DefaultFontSize].w,d0
    HasSize:
    rts
    FamilyMissing:
    movea.l [WidthPtr].w,a0
    move.w [WidthTable::SIZE_FOUND,a0],d0
    move.w [-4,a1,d5.w],d7
    mulu d0,d7
    asl.l #4,d7
    bra.w HasMissing

    ; Only the style is another: adds the difference to all widths.
    OtherStyle:
    addq.l #8,a1
    sub.l [a1],d6
    beq AddSpace
    add.l d6,[a1]
    movea.l [WidthPtr].w,a0
    move.w #FONT_CHARACTERS - 1,d0
    NextWidth:
    add.l d6,[a0]+
    dbf d0,NextWidth

    ; What a space is wider, in the font's own size: times the request's scale, by the answer's.
    AddSpace:
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::SPACE_EXTRA,a0],d7
    subq.l #4,a1
    sub.l [a1],d7
    beq CallDevice
    add.l d7,[a1]
    suba.w #12,a7
    move.w [FontRequest::NUMERATORS + Point::ACROSS,a3],-[a7]
    move.w [FontRequest::DENOMINATORS + Point::ACROSS,a3],-[a7]
    bsr.w DivideWords
    subq.w #4,a7
    move.w [LastFontAnswer + FontAnswer::DENOMINATORS + Point::ACROSS].w,-[a7]
    move.w [LastFontAnswer + FontAnswer::NUMERATORS + Point::ACROSS].w,-[a7]
    bsr.w DivideWords
    bsr.w MultiplyFixed
    move.l d7,-[a7] ; the difference to the last one
    bsr.w MultiplyFixed
    movea.l [WidthPtr].w,a0
    move.l [a7]+,d0
    add.l d0,[WidthTable::WIDTHS + 4 * ' ',a0]

    ; A device with a driver gets the request. *Inside Macintosh* has it get the answer, to change it.
    CallDevice:
    moveq #-1,d0
    move.b [FontRequest::DEVICE,a3],d0
    beq SaveRequest
    moveq #IO_PARAM_BYTES,d1
    suba.l d1,a7
    movea.l a7,a0
    move.w d0,[IoParam::REFERENCE,a0]
    move.w #FONT_DEVICE_CALL,[IoParam::CONTROL_CODE,a0]
    move.l a3,[IoParam::CONTROL_PARAMETERS,a0]
    move.w [FontRequest::DEVICE,a3],[IoParam::CONTROL_PARAMETERS + 4,a0]
    Trap Control
    adda.l d1,a7
    SaveRequest:
    movea.l a3,a0
    lea [LastFontRequest].w,a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::SPACE_EXTRA,a0],[LastExtraSpace].w
    movea.l [WidthPtr].w,a0
    move.b [FractionalWidths].w,[WidthTable::FAMILY_WIDTHS,a0]
    move.b [LastFontAnswer + FontAnswer::STYLE_LEFT].w,[WidthTable::STYLE_FOUND,a0]
    move.w [LastFamily].w,[WidthTable::FAMILY_FOUND,a0]
    move.l [LastFOND].w,[WidthTable::FAMILY_HANDLE,a0]
    lea [WidthTable::FAMILY,a0],a0
    move.l [a3]+,[a0]+
    move.l [a3]+,[a0]+
    move.l [a3]+,[a0]+
    move.l [a3],[a0]
    movem.l [a7]+,d3-d7/a3-a4
    bra.w CheckFont

    ; What the family says that the style makes letters wider, for a size of 1 with 12 bits of fraction.
    MakeExtra:
    movem.l d0-d2/a0,-[a7]
    movea.l [LastFOND].w,a0
    bsr.w LoadFont
    lea [FontFamily::EXTRAS,a0],a0
    moveq #0,d6
    move.w [a0]+,d6 ; plain text
    ext.l d6
    move.b [LastFontAnswer + FontAnswer::STYLE_LEFT].w,d1
    beq HasExtras
    moveq #8 - 1,d0
    NextExtra:
    move.w [a0]+,d2
    ext.l d2
    lsr.w #1,d1
    bcc CountExtra
    add.l d2,d6
    CountExtra:
    dbf d0,NextExtra
    HasExtras:
    asl.l #4,d6
    subq.w #4,a7
    movea.l [WidthPtr].w,a0
    move.w [WidthTable::SIZE_FOUND,a0],d0
    clr.w -[a7] ; times the size
    move.w d0,-[a7]
    move.l d6,-[a7]
    bsr.w MultiplyFixed
    move.l [a7]+,d6
    move.l d6,d0 ; the whole number for <FontAnswer>, rounded
    swap d0
    bpl Rounded
    addq.w #1,d0
    Rounded:
    move.b d0,[LastFontAnswer + FontAnswer::EXTRA].w
    movem.l [a7]+,d0-d2/a0
    tst.b [FractEnable].w
    beq.w UseWholeExtra
    bra.w HasExtra

    ; Takes a scale back from a table at A1, down with 0 in D1, and across with 2.
    TakeScale:
    lea [LastFontAnswer + FontAnswer::NUMERATORS].w,a0
    move.w [a1]+,d0
    move.w d0,[0,a0,d1.w]
    lea [DownFactor].w,a0
    moveq #0,d0
    move.w [WidthTable::DOWN_FACTOR - WidthTable::ACROSS_SCALE,a1],d0
    asl.l #8,d0
    asl.w #1,d1
    neg.w d1
    move.l d0,[0,a0,d1.w]
    rts

    ; Makes the table at A4 in the list the one in use, and puts the last one there. Only the one in use can't be
    ; purged.
    TakeTable:
    move.l [WidthTabHandle].w,d3
    movea.l [a4],a0
    move.l a0,[WidthTabHandle].w
    move.l [a0],[WidthPtr].w
    bclr #PURGEABLE_BIT,[a0]
    move.l d3,[a4]
    movea.l d3,a0
    bset #PURGEABLE_BIT,[a0]
    move.w #-2,[LastFontRequest].w
    rts

    ; Another font than the last one. Is it for another device?
    FindTable:
    movem.l d3-d7,-[a7]
    move.b [FontRequest::STYLE,a3],[LastFontAnswer + FontAnswer::STYLE_LEFT].w
    move.w [FontRequest::DEVICE,a3],d0
    cmp.w [LastFontRequest + FontRequest::DEVICE].w,d0
    beq HasDevice
    bsr.w GetFontDevice
    HasDevice:
    move.l [WidthListHand].w,d0
    and.l [Lo3Bytes].w,d0
    beq FindNew
    move.w [LastFontRequest].w,d1
    addq.w #1,d1 ; the tables don't hold any more
    bne SearchTables
    bsr.w ForgetWidths
    FindNew:
    bra.w Search

    ; Looks for a table for the same request. D5 is how far in the list this is.
    SearchTables:
    movea.l d0,a4
    movea.l [a4],a4
    moveq #0,d5
    move.l #WIDTH_TABLE_BYTES,d0
    NextTable:
    move.l [a4],d1
    beq NewTable
    movea.l d1,a0
    move.l [a0],d1
    beq Purged
    movea.l d1,a1
    movea.l a3,a0
    lea [WidthTable::FAMILY,a1],a1
    cmpm.l [a0]+,[a1]+
    bne OtherTable
    cmpm.l [a0]+,[a1]+
    bne OtherTable
    cmpm.l [a0]+,[a1]+
    bne OtherTable
    cmpm.l [a0]+,[a1]+
    beq HasTable
    OtherTable:
    addq.w #4,a4
    addq.w #4,d5
    cmpi.w #4 * KEPT_WIDTH_TABLES,d5
    bcs NextTable
    subq.w #4,a4
    bra NoRoom

    ; Here it is: takes the rest of what it was made for from it.
    HasTable:
    bsr.w TakeTable
    move.w [a1]+,[LastFamily].w
    movea.l [a1]+,a0
    move.l a0,[LastFOND].w
    beq FamilyDone
    movea.l [a0],a0
    move.b [a0],[WidthListHand].w
    FamilyDone:
    move.b [a1]+,[FractionalWidths].w
    move.b [a1]+,[LastFontAnswer + FontAnswer::STYLE_LEFT].w
    moveq #0,d1
    bsr.w TakeScale
    moveq #2,d1
    bsr.w TakeScale
    movea.l [WidthPtr].w,a1
    movea.l [WidthTable::FONT,a1],a0
    move.l a0,[LastFontAnswer + FontAnswer::FONT].w
    bra HasFont

    ; This one's memory was taken: gets it again, in the system's heap.
    Purged:
    move.l [TheZone].w,-[a7]
    move.l [SysZone].w,[TheZone].w
    Trap ReallocHandle
    move.l [a7]+,[TheZone].w
    bra AddTable
    NewTable:
    Trap NewHandle, IN_SYSTEM
    bne NoRoom
    AddTable:
    movea.l [WidthListHand].w,a4
    movea.l [a4],a4
    lea [0,a4,d5.w],a4
    move.l a0,[a4]
    movea.l [a0],a0
    moveq #-1,d0
    move.l d0,[WidthTable::FONT,a0]
    move.w d0,[WidthTable::FAMILY,a0]
    bra TakeNew

    ; The list is full, and its last table is used again, or there is no memory for another table. In that case the
    ; empty place in the list is taken all the same, unless it is the first one, with 0 for the table: a mistake, it
    ; seems.
    NoRoom:
    tst.w d5
    beq Search
    TakeNew:
    bsr.w TakeTable
    Search:
    bsr.w FindFont
    HasFont:
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    bsr.w LoadFont
    tst.b [FScaleDisable].w
    bne EnlargeSizes
    lea [LastFontAnswer + FontAnswer::ASCENT].w,a1
    move.b [FontRecord::ASCENT + 1,a0],[a1]+
    move.b [FontRecord::DESCENT + 1,a0],[a1]+
    move.b [FontRecord::WIDEST + 1,a0],[a1]+
    move.b [FontRecord::LEADING + 1,a0],[a1]
    SizesDone:
    bra.w MakeStyle

    ; With <FScaleDisable>, the letters can stay smaller, but the lines and the widths are as for the size that was
    ; wanted.
    EnlargeSizes:
    lea [LastFontAnswer + FontAnswer::ASCENT].w,a1
    move.b [FontRecord::ASCENT + 1,a0],d0
    bsr EnlargeByte
    move.b [FontRecord::DESCENT + 1,a0],d0
    bsr EnlargeByte
    move.b [FontRecord::WIDEST + 1,a0],d0
    move.l [AcrossFactor].w,d1
    bsr EnlargeByte::EnlargeBy
    move.b [FontRecord::LEADING + 1,a0],d0
    bsr EnlargeByte
    bra SizesDone
.endproc

;; Gets a resource's address, and loads it if its memory was taken.
;; In: a0 = a handle to it
;; Out: a0 = its address
;; Keeps: d3-d7, a2-a6
.proc LoadFont
    tst.l [a0]
    bne Loaded
    move.l a0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap LoadResource
    Loaded:
    movea.l [a0],a0
    rts
.endproc

;; Enlarges a byte of a <FontAnswer>, and rounds it.
;; In: d0 = the byte, with its sign, a1 = where it goes
;; Out: a1 = after it, d0 = the byte
;; Keeps: d2-d7, a0, a2-a7
.proc EnlargeByte
    move.l [DownFactor].w,d1

    ; The same by the factor in D1.
    EnlargeBy:
    ext.w d0
    swap d0
    clr.w d0
    movem.l d0-d1/a0-a1,-[a7]
    move.l d1,-[a7]
    bsr.w MultiplyFixed
    movem.l [a7]+,d0/a0-a1
    addi.l #FIXED_ONE / 2,d0
    swap d0
    move.b d0,[a1]+
    rts

    ;; One, as a fixed-point number.
    One:
    .byte $00, $01, $00, $00
.endproc

;; Multiplies two fixed-point numbers. That is quick if one of them is 1, or the second one a whole number.
;; In: 4(a7) = a number, 8(a7) = the other one
;; Out: a7 = after the two, (a7) = the product, a long that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc MultiplyFixed
    movea.l [a7]+,a1
    move.l [a7]+,d0
    move.l [a7]+,d1
    move.l a1,-[a7]
    move.l d0,-[a7]
    cmp.l [EnlargeByte::One,pc],d1
    beq SetResult
    move.l d1,[a7]
    cmp.l [EnlargeByte::One,pc],d0
    beq SetResult
    tst.w d1
    bne Multiply
    swap d1
    move.l d2,-[a7]
    move.l d0,d2
    swap d2
    mulu d1,d2
    swap d2
    mulu d1,d0
    add.l d2,d0
    move.l [a7]+,d2
    move.l d0,[a7]
    bra SetResult
    Multiply:
    move.l d1,-[a7]
    move.l d0,-[a7]
    Trap FixMul
    SetResult:
    move.l [a7]+,[4,a7]
    rts
.endproc

;; Divides two words, to a fixed-point number.
;; In: 4(a7) = what to divide by, a word, 6(a7) = what to divide, a word
;; Out: a7 = after the two, (a7) = the result, a long that the caller has made room for
;; Keeps: d2-d7, a2-a6
.proc DivideWords
    movea.l [a7]+,a1
    move.w [a7]+,d0
    move.w [a7]+,d1
    move.l a1,-[a7]
    move.l [EnlargeByte::One,pc],-[a7]
    cmp.w d0,d1
    beq MultiplyFixed::SetResult
    move.w d1,-[a7]
    move.w d0,-[a7]
    Trap FixRatio
    bra MultiplyFixed::SetResult
.endproc

;; Loads a 'FONT' resource, in the ROM too.
;; In: d3 = its number: the font's times 128, and the size
;; Out: a0 = a handle to it, or 0, d0 = the same, zero = set for 0
;; Keeps: d3-d7, a2-a6
.proc GetFont
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    bra Get

    ; The same without loading it.
    FindOnly:
    move.w #FIND_IN_ROM,[RomMapInsert].w
    Get:
    subq.w #4,a7
    move.l #FONT_RESOURCE,-[a7]
    move.w d3,-[a7]
    Trap GetResource
    st [FontAsked].w
    move.l [a7]+,d0
    movea.l d0,a0
    rts
.endproc
