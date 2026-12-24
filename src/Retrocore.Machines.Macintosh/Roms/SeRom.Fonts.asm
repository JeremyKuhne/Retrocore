; retrocore: style=strict
;; Macintosh SE ROM: the Font Manager's work for QuickDraw ($419150-$419831)
;;
;; QuickDraw asks <FMSwapFont> for a font whenever it draws or measures text. That finds the font that fits best, and
;; makes a table of the characters' widths. With more than 128 KB of memory, it keeps up to 12 such tables, to find a
;; font quickly that was in use before. *Inside Macintosh*, Volumes III (INSIDEMAC3) to V (INSIDEMAC5), describe the
;; calls and the tables.
;;
;; Two things are new since the Macintosh Plus. A font that isn't there, or can't be loaded, is replaced by others in
;; turn, up to the system's font in the ROM (<FindFont::NotThere>). And while a font is loaded, another request can
;; come in between: the alert that asks for a disk has text, too. <FontAttempt> tells, and the first request then
;; starts again.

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

;; The frame of a request that needs a new font or a new space, from A6.
.enum FontFrame
    LOCALS = -74
    ;; The styles that the family's table of widths is for: a word.
    WIDTHS_STYLE = -74
    ;; The resource file to go back to at the end, or 0: a word.
    SAVED_MAP = -72
    ;; The parameter block for the device's driver, an <IoParam>.
    CALL = -70
    ;; The style of the last font that the family named: a word.
    STYLE = -20
    ;; The number of its resource: a word.
    RESOURCE = -18
    ;; The <FontRequest> as it is worked on, with the real family and size, and <FontRequest::DRAWING> cleared.
    REQUEST = -16
    ;; The program's <FontRequest>.
    ORIGINAL = 8
.endenum

;; <FontAttempt> for the system's font, whatever the request wants.
SYSTEM_FONT_ATTEMPT = 6

;; <FontAttempt> for a request that comes in while another one is worked on. If one comes in during that, too, it gets
;; one more attempt, and any other what there is.
NESTED_ATTEMPT = 8

;; Sets up the Font Manager, and loads the system's font: the InitFonts trap.
;; Keeps: d3-d7, a2-a6
.proc InitFonts
    clr.w [LastFontAnswer].w
    clr.l [LastFontAnswer + FontAnswer::FONT].w
    moveq #-1,d2
    move.w d2,[LastFamily].w
    clr.l [LastFOND].w
    bsr.w UseScreenFonts
    clr.w [LastFontRequest + FontRequest::DEVICE].w
    clr.b [FScaleDisable].w
    clr.b [FractEnable].w
    st [FontAttempt].w
    move.w [SPFont].w,[ApFontID].w
    addq.w #1,[ApFontID].w
    move.b #12,[DefaultFontSize].w

    ; The tables of widths stay in the system's heap when another program starts.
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

    ; QuickDraw calls the trap's routine itself.
    HasTables:
    move.l [ToolboxTable + 4 * (Traps::FMSwapFont & $01FF)].w,[SwapFontRoutine].w
    bsr ForgetWidths

    ; A <FontRequest> for the system's font at its own size.
    move.l [OneOne].w,-[a7]
    move.l [OneOne].w,-[a7]
    clr.l -[a7]
    clr.l -[a7]
    subq.w #4,a7
    pea [4,a7]
    Trap FMSwapFont
    adda.w #4 + FONT_REQUEST_BYTES,a7
    move.l [LastFontAnswer + FontAnswer::FONT].w,[ROMFont0].w
    rts
    NoMemory:
    moveq #OUT_OF_MEMORY_ERROR,d0
    Trap SysError
.endproc

;; Marks all <WidthTable>s as not valid, and the last request.
;; Out: a0 = the <WidthTable> in use, d2 = -1
;; Keeps: d3-d7, a2-a6
.proc ForgetWidths
    moveq #-1,d2
    move.l d2,[LastExtraSpace].w
    move.l [WidthListHand].w,d0
    beq MarkCurrent
    movea.l d0,a1
    movea.l [a1],a1
    moveq #KEPT_WIDTH_TABLES - 1,d1
    NextTable:
    move.l [a1]+,d0
    beq MarkCurrent
    movea.l d0,a0
    move.l [a0],d0
    beq CountTable ; its memory was taken
    movea.l [a0],a0
    move.l d2,[WidthTable::FONT,a0]
    move.w d2,[WidthTable::FAMILY,a0]
    CountTable:
    dbf d1,NextTable

    ; Only the one in use and the last request.
    MarkCurrent:
    moveq #-1,d2
    bsr GetWidthTable
    move.l d2,[WidthTable::FONT,a0]
    move.w d2,[WidthTable::FAMILY,a0]
    move.w d2,[LastFontRequest].w
    rts
.endproc

;; Gets the address of the <WidthTable> in use.
;; Out: a0 = its address
;; Keeps: d0-d7, a1-a7
.proc GetWidthTable
    movea.l [WidthTabHandle].w,a0
    movea.l [a0],a0
    rts
.endproc

;; Gets the font and the size that a request really means: 0 is the system's font, and <APPLICATION_FONT> the one of
;; <ApFontID>. The size 0 is <SysFontSize> for the font 0, and else, or if that is 0 too, <DefaultFontSize>, or 12.
;; In: a3 = the <FontRequest>
;; Out: d0 = the family's number in the high word, and the size in the low word
;; Keeps: d2-d7, a0-a7
.proc GetRealFont
    moveq #0,d1
    move.w [a3],d0
    bne UseDefault
    move.w [SysFontFam].w,d0
    move.w [SysFontSize].w,d1
    bne HasFamily
    UseDefault:
    move.b [DefaultFontSize].w,d1
    bne CheckFamily
    moveq #12,d1
    CheckFamily:
    cmpi.w #APPLICATION_FONT,d0
    bne HasFamily
    move.w [ApFontID].w,d0
    HasFamily:
    swap d0
    move.w [FontRequest::SIZE,a3],d0
    bne Done
    move.w d1,d0
    Done:
    rts
.endproc

;; Gets the font for a text, and the <WidthTable> for it, <WidthPtr>: the FMSwapFont trap.
;; In: 4(a7) = a <FontRequest>, a5 = where the address of <QuickDrawGlobals> is, or not, while <NoQuickDraw> is negative
;; Out: a7 = after the request's address, (a7) = <LastFontAnswer>, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc FMSwapFont
    lea [LastFontAnswer].w,a0
    move.l a0,[8,a7]
    moveq #-1,d2
    cmp.l [LastExtraSpace].w,d2
    beq.w Find

    ; <FontAttempt> is -1 unless this comes while another request is worked on.
    addq.b #1,[FontAttempt].w
    beq CheckFont
    bsr ForgetWidths::MarkCurrent
    cmpi.b #NESTED_ATTEMPT + 1,[FontAttempt].w
    beq.w FindFont::FindSystemFont
    bgt.w HasFont
    move.b #NESTED_ATTEMPT,[FontAttempt].w

    ; Is it the last request again, or one that means the same font and size?
    CheckFont:
    movea.l [4,a7],a0
    lea [LastFontRequest].w,a1
    cmpm.l [a0]+,[a1]+
    beq CheckStyle
    move.l a3,-[a7]
    movea.l [4 + 4,a7],a3
    bsr GetRealFont
    move.l d0,d2
    lea [LastFontRequest].w,a3
    bsr GetRealFont
    movea.l [a7]+,a3
    cmp.l d2,d0
    bne Find
    move.l [-4,a0],[-4,a1]

    ; The style and the device; <FontRequest::DRAWING> can be another.
    CheckStyle:
    cmpm.l [a0]+,[a1]+
    beq CheckScale
    move.l -[a0],d0
    move.l -[a1],d1
    eor.l d0,d1
    andi.l #$FF00FFFF,d1
    bne Find
    move.l [a0]+,[a1]+
    CheckScale:
    cmpm.l [a0]+,[a1]+
    bne Find
    cmpm.l [a0]+,[a1]+
    bne Find

    ; Only the width of a space can be another, which is the port's.
    tst.b [NoQuickDraw].w
    bmi SameRequest
    movea.l [a5],a0
    move.l [a0],d0
    beq SameRequest ; no port
    movea.l d0,a0
    move.l [LastExtraSpace].w,d0
    cmp.l [DrawingPort::SPACE_EXTRA,a0],d0
    beq SameRequest
    link a6,#FontFrame::LOCALS
    clr.w [FontFrame::SAVED_MAP,a6]
    movem.l d3-d7/a2-a4,-[a7]
    movea.l [FontFrame::ORIGINAL,a6],a3
    subq.b #2,[FontAttempt].w
    bra.w AddStyleExtra::SetSpace
    Find:
    bra TakeFont
    SameRequest:
    subq.b #2,[FontAttempt].w

    ; The font must be in memory. If it can't be loaded, <LoadFont> looks for another one with a frame that isn't there:
    ; A3 and A6 are the caller's here. A mistake, it seems.
    LoadAgain:
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    tst.l [a0]
    bne HasFont
    bsr LoadFont::Load
    beq Find
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    bsr.w MakeHeights
    HasFont:
    movea.l [WidthTabHandle].w,a0
    move.l [a0],[WidthPtr].w
    st [FontAttempt].w
    movea.l [a7]+,a0
    addq.w #4,a7
    jmp [a0]
.endproc

;; Takes a scale back from a <WidthTable>.
;; In: a1 = the scale in the table, <WidthTable::DOWN_SCALE> with d1 = 0 or <WidthTable::ACROSS_SCALE> with d1 = 2
;; Out: a1 = after it, <LastFontAnswer> has the scale, and <DownFactor> or <AcrossFactor> what is missing of it
;; Keeps: d2-d7, a2-a7
.proc TakeScale
    lea [LastFontAnswer + FontAnswer::NUMERATORS].w,a0
    move.w [a1]+,[0,a0,d1.w]
    lea [DownFactor].w,a0
    moveq #0,d0
    move.w [WidthTable::DOWN_FACTOR - WidthTable::ACROSS_SCALE,a1],d0
    asl.l #8,d0
    add.w d1,d1
    neg.w d1
    move.l d0,[0,a0,d1.w]
    rts
.endproc

;; Gets a font's or a family's address, and loads it if its memory was taken. If that fails, or if another request came
;; in between, this doesn't return, and goes on with <FindFont::NotThere>.
;; In: a0 = a handle to it, a3 = the <FontRequest>, a6 = the <FontFrame>
;; Out: a0 = its address, zero = clear
;; Keeps: d3-d7, a2-a6
.proc LoadFont
    tst.l [a0]
    bne Loaded
    Load:
    move.l a0,-[a7]
    move.w #LOOK_IN_ROM,[RomMapInsert].w
    Trap LoadResource
    cmpi.b #-1,[FontAttempt].w
    beq Failed
    tst.l [a0]
    beq Failed
    Loaded:
    movea.l [a0],a0
    rts
    Failed:
    bra.w FindFont::NotThere
.endproc

;; The part of <FMSwapFont> for another font than the last one's: takes a <WidthTable> that was made for the same
;; request, or finds the font and makes one.
;; In: (a7) = <FMSwapFont>'s return address, and its parameters after it
.proc TakeFont
    link a6,#FontFrame::LOCALS
    clr.w [FontFrame::SAVED_MAP,a6]
    movem.l d3-d7/a2-a4,-[a7]
    HasFrame:
    movea.l [FontFrame::ORIGINAL,a6],a0
    lea [FontFrame::REQUEST,a6],a1
    moveq #FONT_REQUEST_BYTES,d0
    Trap BlockMove
    movea.l a1,a3
    move.b [FontRequest::STYLE,a3],[LastFontAnswer + FontAnswer::STYLE_LEFT].w
    move.w [FontRequest::DEVICE,a3],d0
    cmp.w [LastFontRequest + FontRequest::DEVICE].w,d0
    beq TryFont
    bsr.w GetFontDevice

    ; <FindFont::NotThere> comes back to here, with another font in the request.
    TryFont:
    bsr.w GetRealFont
    move.l d0,[a3]
    clr.b [FontRequest::DRAWING,a3]
    lea [FontAttempt].w,a4
    cmpi.b #SYSTEM_FONT_ATTEMPT,[a4]
    blt HasFamily
    clr.w [a3] ; the font 0 itself, and not <SysFontFam>
    HasFamily:
    tst.b [a4]
    bpl FindTable
    bsr.w ForgetWidths::MarkCurrent
    clr.b [a4]
    FindTable:
    move.l [WidthListHand].w,d0
    beq FindNew
    moveq #-1,d2
    cmp.l [LastExtraSpace].w,d2 ; no table holds any more
    beq ForgetAll
    cmp.w [LastFontRequest].w,d2
    bne SearchTables
    bra FindNew
    ForgetAll:
    bsr.w ForgetWidths
    FindNew:
    bra.w TakeNew

    ; Looks for a table for the same request. D5 is how far in the list this is, D2 where a table's memory was taken, D3
    ; where one isn't valid, and D7 where the last one with memory is: -1 for none. D4 says if the list is full, and D6
    ; if the table was found.
    SearchTables:
    movea.l d0,a4
    movea.l [a4],a4
    moveq #-1,d2
    moveq #-1,d3
    sf d4
    moveq #-4,d5
    sf d6
    moveq #-1,d7
    NextTable:
    addq.w #4,d5
    move.l [a4],d1
    beq EndOfTables
    movea.l d1,a0
    move.l [a0],d0
    beq Purged
    move.w d5,d7
    movea.l d0,a1
    moveq #FONT_REQUEST_BYTES / 4 - 1,d1
    movea.l a3,a0
    lea [WidthTable::FAMILY,a1],a1
    cmpi.w #-1,[a1]
    bne Compare
    move.w d5,d3
    Compare:
    cmpm.l [a0]+,[a1]+
    dbne d1,Compare
    bne OtherTable

    ; Here it is: takes the rest of what it was made for from it.
    st d6
    move.w [a1]+,[LastFamily].w
    movea.l [a1]+,a0
    move.l a0,[LastFOND].w
    beq FamilyDone
    bsr.w LoadFont
    move.b [a0],[FamilyFlags].w
    FamilyDone:
    move.b [a1]+,[FractionalWidths].w
    move.b [a1]+,[LastFontAnswer + FontAnswer::STYLE_LEFT].w
    moveq #0,d1
    bsr.w TakeScale
    moveq #2,d1
    bsr.w TakeScale
    movea.l [a4],a0
    movea.l [a0],a1
    movea.l [WidthTable::FONT,a1],a1
    move.l a1,[LastFontAnswer + FontAnswer::FONT].w
    bra MoveTables
    Purged:
    move.w d5,d2
    OtherTable:
    addq.w #4,a4
    cmpi.w #4 * (KEPT_WIDTH_TABLES - 1),d5
    bcs NextTable
    st d4
    subq.w #4,a4

    ; It isn't in the list. If the one in use isn't valid, that one is taken; else it goes to the list, and another one
    ; is needed: one that isn't valid, or if the system's heap has room, one whose memory was taken or a new one, and
    ; else the one that hasn't been in use for the longest time.
    EndOfTables:
    movea.l [WidthTabHandle].w,a1
    movea.l [a1],a1
    cmpi.w #-1,[WidthTable::FAMILY,a1]
    beq TakeNew
    exg d3,d5
    tst.w d5
    bpl AddTable
    move.l #WIDTH_TABLE_BYTES,d1
    movea.l [TheZone].w,a1
    move.l [SysZone].w,[TheZone].w
    Trap FreeMem
    move.l a1,[TheZone].w
    cmp.l d1,d0
    ble TakeLast
    move.l d1,d0
    move.w d2,d5
    bpl AddTable
    tst.b d4
    bne TakeLast
    move.w d3,d5
    Trap NewHandle, IN_SYSTEM
    bne TakeNew
    bra AddTable
    TakeLast:
    move.w d7,d5
    bmi TakeNew

    ; Takes the table in the place D5 of the list, or the new one of A0 for an empty place.
    AddTable:
    movea.l [WidthListHand].w,a4
    movea.l [a4],a4
    lea [0,a4,d5.w],a4
    move.l [a4],d1
    beq MoveTables
    movea.l d1,a0
    tst.l [a0]
    bne MoveTables
    Trap ReallocHandle
    bne TakeNew
    bra AddTable

    ; The list is in the order of use. The table that was in use becomes the first one, and those up to the place of the
    ; new one move on by one. Only the one in use can't be purged.
    MoveTables:
    bra CountMove
    NextMove:
    move.l -[a4],[4,a4]
    CountMove:
    subq.w #4,d5
    bpl NextMove
    move.l [WidthTabHandle].w,d1
    move.l a0,[WidthTabHandle].w
    Trap HNoPurge
    move.l d1,[a4]
    movea.l d1,a0
    Trap HPurge
    tst.b d6
    bne HasFont
    TakeNew:
    bsr.w ForgetWidths::MarkCurrent
    bsr.w FindFont
    HasFont:
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    bsr.w LoadFont
    tst.b [FScaleDisable].w
    bne EnlargeByte::EnlargeSizes
    lea [LastFontAnswer + FontAnswer::ASCENT].w,a1
    move.b [FontRecord::ASCENT + 1,a0],[a1]+
    move.b [FontRecord::DESCENT + 1,a0],[a1]+
    move.b [FontRecord::WIDEST + 1,a0],[a1]+
    move.b [FontRecord::LEADING + 1,a0],[a1]
    bra EnlargeByte::MakeStyle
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
    movem.l d0-d3/a0-a1,-[a7]
    Trap FixMul
    Trap FixRound
    move.w [a7]+,d0
    addq.w #2,a7
    movem.l [a7]+,a0-a1
    move.b d0,[a1]+
    rts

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
    bsr EnlargeBy
    move.b [FontRecord::LEADING + 1,a0],d0
    bsr EnlargeByte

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
    btst #TextStyle::UNDERLINE,[LastFontAnswer + FontAnswer::STYLE_LEFT].w
    beq MakeWidths
    lea [LastFontAnswer + FontAnswer::UNDERLINE_OFFSET].w,a0
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+

    ; The widths, unless the table was found with them. D6 is what the style makes each letter wider, a fixed-point
    ; number.
    MakeWidths:
    bsr.w GetWidthTable
    cmpi.w #-1,[WidthTable::FAMILY,a0]
    bne.w AddStyleExtra::SetSpace
    move.l [LastFOND].w,d0
    beq.w UseWholeExtra
    tst.b [Variable0BB3].w
    bne CheckFamily
    tst.b [FontRequest::DEVICE,a3]
    bne.w UseWholeExtra
    CheckFamily:
    btst #WHOLE_STYLES_BIT,[FamilyFlags].w
    bne UseWholeExtra
    btst #ALWAYS_FRACTIONAL_BIT,[FamilyFlags].w
    bne MakeExtra
    tst.b [FractEnable].w
    beq UseWholeExtra

    ; What the family says that the style makes letters wider, for a size of 1 with 12 bits of fraction. What its table
    ; of widths already has isn't added again.
    MakeExtra:
    movea.l d0,a0
    bsr.w LoadFont
    tst.w [FontFamily::LAST,a0]
    beq UseWholeExtra
    lea [FontFamily::EXTRAS,a0],a0
    move.w [a0]+,d6 ; plain text
    ext.l d6
    move.b [LastFontAnswer + FontAnswer::STYLE_LEFT].w,d1
    beq HasExtras
    btst #NO_FAMILY_WIDTHS_BIT,[FamilyFlags].w
    bne AddExtras
    move.w [FontFrame::WIDTHS_STYLE,a6],d0
    not.w d0
    and.w d0,d1
    AddExtras:
    moveq #8 - 1,d0
    NextExtra:
    move.w [a0]+,d2
    lsr.w #1,d1
    bcc CountExtra

    ; A number up to $8FFF is a sign and a size, and not a negative number with 16 bits.
    cmpi.w #$8FFF,d2
    bgt HasSign
    bclr #15,d2
    neg.w d2
    HasSign:
    ext.l d2
    add.l d2,d6
    CountExtra:
    dbf d0,NextExtra
    HasExtras:
    asl.l #4,d6
    subq.w #4 + 2,a7
    clr.w -[a7] ; times the size
    bsr.w GetWidthTable
    move.w [WidthTable::SIZE_FOUND,a0],-[a7]
    move.l d6,-[a7]
    Trap FixMul
    move.l [a7],d6
    Trap FixRound
    move.w [a7]+,d0 ; the whole number for <FontAnswer>
    move.b d0,[LastFontAnswer + FontAnswer::EXTRA].w
    tst.b [FractEnable].w
    bne HasExtra
    UseWholeExtra:
    moveq #0,d6
    move.b [LastFontAnswer + FontAnswer::EXTRA].w,d6
    ext.w d6
    swap d6
    HasExtra:
    bsr.w GetWidthTable
    lea [WidthTable::SPACE_EXTRA,a0],a1
    clr.l [a1]+
    move.l d6,[a1]
    adda.w #WidthTable::FAMILY_FOUND - WidthTable::STYLE_EXTRA,a1
    move.w [LastFamily].w,[a1]+
    move.l [LastFOND].w,[a1]
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    bsr.w LoadFont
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
    add.l d0,d0
    lea [FontRecord::WIDTHS,a0,d0.l],a1
    moveq #0,d7
    tst.b [FractEnable].w
    beq WholeMissing
    btst #FONT_WIDTHS_BIT,d2
    bne FontMissing
    btst #NO_FAMILY_WIDTHS_BIT,[FamilyFlags].w
    bne WholeMissing
    move.l a4,d0
    beq WholeMissing
    movea.l [LastFOND].w,a1
    movea.l [a1],a1
    adda.l a4,a1
    bsr.w GetWidthTable
    move.w [WidthTable::SIZE_FOUND,a0],d0
    move.w [-4,a1,d5.w],d7
    muls d0,d7
    asl.l #4,d7
    bra HasMissing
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
    move.l d7,d0
    bsr AddStyleExtra
    move.l d0,d7
    bsr.w GetWidthTable
    bra CountBefore
    NextBefore:
    move.l d7,[a0]+
    CountBefore:
    dbf d3,NextBefore
    clr.b [FractionalWidths].w
    tst.b [FractEnable].w
    beq AddStyleExtra::NextWhole
    btst #FONT_WIDTHS_BIT,d2
    beq CheckTable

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
    bsr AddStyleExtra
    SetFractional:
    move.l d0,[a0]+
    dbf d1,NextFractional
    st [FractionalWidths].w
    bra AddStyleExtra::SetAfter

    ; The family's widths: words with 12 bits of fraction, for a size of 1.
    CheckTable:
    btst #NO_FAMILY_WIDTHS_BIT,[FamilyFlags].w
    bne AddStyleExtra::NextWhole
    move.l a4,d0
    beq AddStyleExtra::NextWhole
    movea.l [WidthTabHandle].w,a4
    movea.l [a4],a4
    move.w [WidthTable::SIZE_FOUND,a4],-[a7]
    movea.l d0,a4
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
    bsr AddStyleExtra
    SetOfFamily:
    move.l d0,[a0]+
    dbf d1,NextOfFamily
    addq.w #2,a7
    st [FractionalWidths].w
    bra AddStyleExtra::SetAfter
.endproc

;; Adds to a width what the style makes it wider, and enlarges it if the widths make up for the scale. A character
;; without a width doesn't get one.
;; In: d0 = the width, a fixed-point number, d5 = not 0 to enlarge it, a byte, d6 = what the style adds, a fixed-point
;;   number
;; Out: d0 = the width
;; Keeps: d1-d7, a0-a7
.proc AddStyleExtra
    tst.l d0
    beq Done
    add.l d6,d0
    tst.b d5
    beq Done
    movem.l d0-d1/a0-a1,-[a7]
    move.l [AcrossFactor].w,-[a7]
    Trap FixMul
    movem.l [a7]+,d0/a0-a1
    Done:
    rts

    ; <EnlargeByte> goes on here. Whole widths: the low byte of a character's word, or -1 in the word for one that isn't
    ; there.
    NextWhole:
    moveq #0,d0
    move.w [a1]+,d3
    cmpi.w #-1,d3
    bne HasWhole
    move.l d7,d0
    bra SetWhole
    HasWhole:
    move.b d3,d0
    swap d0
    bsr AddStyleExtra
    SetWhole:
    move.l d0,[a0]+
    dbf d1,NextWhole
    SetAfter:
    move.w #FONT_CHARACTERS - 1,d0
    sub.w d4,d0
    bra CountAfter
    NextAfter:
    move.l d7,[a0]+
    CountAfter:
    dbf d0,NextAfter

    ; What a space is wider, in the font's own size: times the request's scale, by the answer's.
    SetSpace:
    bsr.w GetWidthTable
    lea [WidthTable::SPACE_EXTRA,a0],a1
    move.l [a1],d7
    tst.b [NoQuickDraw].w
    bmi AddSpace
    movea.l [a5],a0
    move.l [a0],d0
    beq AddSpace ; no port
    movea.l d0,a0
    move.l [DrawingPort::SPACE_EXTRA,a0],d7
    AddSpace:
    move.l d7,[LastExtraSpace].w
    sub.l [a1],d7
    beq CallDevice
    add.l d7,[a1]
    suba.w #12,a7
    move.w [FontRequest::NUMERATORS + Point::ACROSS,a3],-[a7]
    move.w [FontRequest::DENOMINATORS + Point::ACROSS,a3],-[a7]
    Trap FixRatio
    subq.w #4,a7
    move.w [LastFontAnswer + FontAnswer::DENOMINATORS + Point::ACROSS].w,-[a7]
    move.w [LastFontAnswer + FontAnswer::NUMERATORS + Point::ACROSS].w,-[a7]
    Trap FixRatio
    Trap FixMul
    move.l d7,-[a7] ; the difference to the last one
    Trap FixMul
    bsr.w GetWidthTable
    move.l [a7]+,d0
    add.l d0,[WidthTable::WIDTHS + 4 * ' ',a0]

    ; A device with a driver gets the request. *Inside Macintosh* has it get the answer, to change it.
    CallDevice:
    moveq #-1,d0
    move.b [FontRequest::DEVICE,a3],d0
    beq SaveRequest
    lea [FontFrame::CALL,a6],a0
    move.w d0,[IoParam::REFERENCE,a0]
    move.w #FONT_DEVICE_CALL,[IoParam::CONTROL_CODE,a0]
    move.l a3,[IoParam::CONTROL_PARAMETERS,a0]
    move.w [FontRequest::DEVICE,a3],[IoParam::CONTROL_PARAMETERS + 4,a0]
    Trap Control

    ; The request is the last one now, and a new table gets it, with the real family and size.
    SaveRequest:
    movea.l [FontFrame::ORIGINAL,a6],a3
    movea.l a3,a0
    lea [LastFontRequest].w,a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    bsr.w GetWidthTable
    cmpi.w #-1,[WidthTable::FAMILY,a0]
    bne TableDone
    move.b [FractionalWidths].w,[WidthTable::FAMILY_WIDTHS,a0]
    move.b [LastFontAnswer + FontAnswer::STYLE_LEFT].w,[WidthTable::STYLE_FOUND,a0]
    lea [WidthTable::FAMILY,a0],a1
    bsr.w GetRealFont
    move.l d0,[a1]+
    addq.w #FontRequest::STYLE,a3
    move.l [a3]+,[a1]+
    clr.b [FontRequest::DRAWING - FontRequest::NUMERATORS,a1]
    move.l [a3]+,[a1]+
    move.l [a3],[a1]
    TableDone:
    movem.l [a7]+,d3-d7/a2-a4
    move.w [FontFrame::SAVED_MAP,a6],d0
    beq MapDone
    move.w d0,[CurMap].w
    MapDone:
    unlk a6
    bra.w FMSwapFont::LoadAgain
.endproc
