; retrocore: style=strict
;; Macintosh 64K ROM: the Font Manager's work for QuickDraw ($40B24A-$40B413)
;;
;; QuickDraw asks <FMSwapFont> for a font whenever it draws or measures text. If the request isn't the last one again,
;; that has <FindFont> look for the font that fits best, and finds what the style needs. A font is a resource whose
;; number is 128 times the font's, and the size. *Inside Macintosh*, Volume I (INSIDEMAC1), describes the calls.
;;
;; Before it are QuickDraw's jumps to the cursor's routines.

;; A type of resource, 'FONT': a font.
FONT_RESOURCE = 'F' << 24 | 'O' << 16 | 'N' << 8 | 'T'

;; A type of resource, 'FWID': the widths of a font's letters, which is a <FontRecord> without the image.
FONT_WIDTHS_RESOURCE = 'F' << 24 | 'W' << 16 | 'I' << 8 | 'D'

;; The bits that the size takes in the number of a font's resource. The font's number is in those above.
FONT_SIZE_MASK = $7F

;; The size of the system's font, in points.
SYSTEM_FONT_SIZE = 12

;; The number of the application's font: a place holder for <ApFontID>.
;; Also: applFont (INSIDEMAC3)
APPLICATION_FONT = 1

;; The call of a device's driver for its fonts: to get its <FontDevice>, or to tell it of a <FontRequest>.
;; Also: fMgrCtl1 (INSIDEMAC3)
FONT_DEVICE_CALL = 8

;; The dots to an inch that a font's size is for.
FONT_DOTS_PER_INCH = 80

;; One, as a fixed-point word with 8 bits of fraction.
FACTOR_ONE = $0100

;; The bit of a master pointer that lets a block be purged.
PURGEABLE_BIT = 6

;; Goes to <ShowCursor>, by its vector.
ShowCursorJump:
    move.l [ShowCursorRoutine].w,-[a7]
    rts

;; Goes to <HideCursor>, by its vector.
HideCursorJump:
    move.l [CursorRoutines].w,-[a7]
    rts

;; Goes to <SetCursorImage>, by its vector.
SetCursorJump:
    move.l [SetCursorRoutine].w,-[a7]
    rts

;; Goes to the routine at <InitCursorRoutine>.
InitCursorJump:
    move.l [InitCursorRoutine].w,-[a7]
    rts

;; Goes to the routine at <ObscureCursorRoutine>.
ObscureCursorJump:
    move.l [ObscureCursorRoutine].w,-[a7]
    rts

;; Goes to <ShieldCursor>, by its vector.
ShieldCursorJump:
    move.l [ShieldCursorRoutine].w,-[a7]
    rts

;; Goes to the routine at <ScreenAddressRoutine>.
ScreenAddressJump:
    move.l [ScreenAddressRoutine].w,-[a7]
    rts

;; Goes to the routine at <ScreenSizeRoutine>.
ScreenSizeJump:
    move.l [ScreenSizeRoutine].w,-[a7]
    rts

;; Gets the font for a text: the FMSwapFont trap. <SwapFontRoutine> does it.
;; In: 4(a7) = a <FontRequest>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the request's address, (a7) = the <FontAnswer>, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc FMSwapFont
    move.l [SwapFontRoutine].w,-[a7]
    rts
.endproc

;; Sets up the Font Manager: the InitFonts trap.
;; Keeps: d3-d7, a2-a6
.proc InitFonts
    move.l d3,-[a7]

    ; No request is like this one.
    moveq #-1,d0
    move.w d0,[LastFontRequest].w
    bsr.w UseScreenFonts
    clr.w [LastFontRequest + FontRequest::DEVICE].w
    clr.b [FScaleDisable].w

    ; The number itself: *Inside Macintosh* has the setting be 1 less, and the 128 KB ROM adds that.
    move.w [SPFont].w,[ApFontID].w
    moveq #SYSTEM_FONT_SIZE,d3
    move.w d3,[FontAsked].w ; clears the byte, as the size is in the next one
    bsr.w GetWhole
    move.l a0,[ROMFont0].w
    move.l [a7]+,d3
    lea [SwapFont,pc],a0
    move.l a0,[SwapFontRoutine].w
    rts
.endproc

;; Where <SwapFont> goes if the last request was for the letters, too, and this one isn't, or the other way round. Then
;; the last font serves only a request that isn't for them.
;; In: a3 = the <FontRequest>, a0 = the address of its device, a1 = that of the last one's, d0 = its style, d1 = the
;;   last one's, (a7) = A3 as <SwapFont>'s caller had it
.proc CheckDrawing
    tst.b [FontRequest::DRAWING,a3]
    beq SwapFont::CheckDevice
    Search:
    bra.w SwapFont::Search
.endproc

;; Gets the font for a text, by <SwapFontRoutine>.
;; In: 4(a7) = a <FontRequest>, a5 = where the address of <QuickDrawGlobals> is
;; Out: a7 = after the request's address, (a7) = the <FontAnswer>, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc SwapFont
    lea [LastFontAnswer].w,a0
    move.l a0,[8,a7]
    move.l a3,-[a7]
    movea.l [8,a7],a3
    clr.w [LastFontAnswer].w ; no error

    ; Is it the last request again? Then the answer is, too. The style can be another one: only what it needs is new
    ; then.
    movea.l a3,a0
    lea [LastFontRequest].w,a1
    cmpm.l [a0]+,[a1]+
    bne CheckDrawing::Search
    move.b [a0]+,d0 ; the styles
    move.b [a1]+,d1
    cmpm.b [a0]+,[a1]+ ; are the letters wanted?
    bne CheckDrawing
    CheckDevice:
    cmpm.w [a0]+,[a1]+
    bne CheckDrawing::Search
    cmpm.l [a0]+,[a1]+
    bne CheckDrawing::Search
    cmpm.l [a0]+,[a1]+
    bne CheckDrawing::Search
    cmp.b d1,d0
    bne NewStyle

    ; The font's memory can have been taken. Without the font's resource, it is the system's.
    Reload:
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    tst.l [a0]
    bne Done
    move.l a0,-[a7]
    Trap LoadResource
    tst.w [ResErr].w
    beq Done
    move.l [ROMFont0].w,[LastFontAnswer + FontAnswer::FONT].w
    Done:
    movea.l [a7]+,a3
    move.l [a7]+,[a7]
    rts
    NewStyle:
    movem.l d3-d7,-[a7]

    ; Adds up what each part of the style does to the letters, by the <FontDevice>.
    SetStyle:
    lea [LastFontAnswer + FontAnswer::BOLD].w,a0
    clr.l [a0]+
    clr.w [a0]+
    clr.b [a0]+
    move.b [FontRequest::STYLE,a3],d1
    beq CallDevice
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
    beq CallDevice
    lea [LastFontAnswer + FontAnswer::UNDERLINE_OFFSET].w,a0
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+
    move.b [a1]+,[a0]+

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
    move.b [FontAsked].w,[LastFontRequest + FontRequest::DRAWING].w ; if the letters are there
    movem.l [a7]+,d3-d7
    bra.w Reload

    ; Another font.
    Search:
    movem.l d3-d7,-[a7]
    move.w [FontRequest::DEVICE,a3],d0
    cmp.w [LastFontRequest + FontRequest::DEVICE].w,d0
    beq SameDevice
    bsr.w GetFontDevice
    SameDevice:
    bsr FindFont
    movea.l [LastFontAnswer + FontAnswer::FONT].w,a0
    move.l a0,-[a7]
    Trap LoadResource
    movea.l [a0],a0
    lea [LastFontAnswer + FontAnswer::ASCENT].w,a1
    move.b [FontRecord::ASCENT + 1,a0],[a1]+
    move.b [FontRecord::DESCENT + 1,a0],[a1]+
    move.b [FontRecord::WIDEST + 1,a0],[a1]+
    move.b [FontRecord::LEADING + 1,a0],[a1]
    bra.w SetStyle
.endproc

;; Gets the size that the text is to have, before it is enlarged.
;; In: a3 = the <FontRequest>
;; Out: d5 = the size, a word: the request's, or <DefaultFontSize> for 0
;; Keeps: d0-d4, d6-d7, a0-a7
.proc GetFontSize
    move.w [FontRequest::SIZE,a3],d5
    bne HasSize
    move.b [DefaultFontSize].w,d5
    HasSize:
    rts
.endproc

;; Gets a font. If its letters aren't to be drawn, their widths alone do, which can be a resource, too.
;; In: d3 = the resource's number: the font's times 128, and the size, a3 = the <FontRequest>
;; Out: a0 = a handle to it, or 0, d0 = the same, zero = set for 0, FontAsked = 0 if it has only the widths
;; Keeps: d3-d7, a2-a6
.proc GetFont
    tst.b [FontRequest::DRAWING,a3]
    bne GetWhole
    subq.w #4,a7
    clr.b [FontAsked].w
    move.l #FONT_WIDTHS_RESOURCE,-[a7]
    move.w d3,-[a7]
    Trap GetResource
    move.l [a7]+,d0
    bne SetResult
.endproc

GetWhole:
    ; The same, with the letters.
    subq.w #4,a7
    move.l #FONT_RESOURCE,-[a7]
    move.w d3,-[a7]
    Trap GetResource
    st [FontAsked].w
    move.l [a7]+,d0
SetResult:
    movea.l d0,a0
    rts

;; Changes the size in a font's resource number.
;; In: d0 = the size, a word, d3 = the resource's number
;; Out: d3 = the number of the same font in that size
;; Keeps: d0-d2, d4-d7, a0-a7
.proc SetFontSize
    andi.w #~FONT_SIZE_MASK & $FFFF,d3
    or.w d0,d3
    rts
.endproc
