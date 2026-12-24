; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the windows' definition procedure ($41C33E-$41C9D7 and $4395A4-$439C3F)
;;
;; The resource 'WDEF' 0, version 5, for the standard windows. The Window Manager calls it with a <WindowMessage>: it
;; draws a window's frame, says which part of it a point is in, and makes the regions for the frame and the content.
;;
;; The kinds are a document's window, with a title, a shadow of a point, and boxes to close, zoom and size it, a
;; dialog's double frame, a plain frame, and a frame with a shadow of two points.
;;
;; A window that can be zoomed keeps two rectangles, for its own size and for the whole screen, <ZoomData>. It counts as
;; zoomed if it is within 7 points of the second.

;; The stack of the definition procedure, as offsets from A6: the font's measures as <GetFontInfo> gives them, of which
;; the last two are written over with the title's, a region for any use, and the parameters.
.enum WindowDefinitionCall
    LOCALS = -12
    ;; A region's handle.
    REGION = -12
    ;; Where a title's text is in its line.
    ASCENT = -8
    DESCENT = -6
    ;; How many lines the title has.
    TITLE_LINES = -4
    ;; How many lines are above the title's boxes.
    BOX_TOP = -2
    ;; The message's parameter: a point, an address or a number.
    PARAMETER = 8
    ;; One of <WindowMessage>: a word.
    MESSAGE = 12
    ;; The window.
    WINDOW = 14
    ;; The window's kind, one of <WindowShape>, and <NO_SIZE_BOX_BIT> and <ZOOM_BOX_BIT>: a word.
    KIND = 18
    ;; The answer, for <WindowMessage::HIT> one of <WindowHit>: a long.
    ANSWER = 20
.endenum

;; How many bytes the parameters have.
WINDOW_DEFINITION_PARAMETERS = 12

;; The low two bits of <WindowDefinitionCall::KIND>.
.enum WindowShape
    ;; A document's window, with a title.
    ;; Also: documentProc (INSIDEMAC3)
    DOCUMENT = 0
    ;; A double frame.
    ;; Also: dBoxProc (INSIDEMAC3)
    DIALOG = 1
    ;; A plain frame.
    ;; Also: plainDBox (INSIDEMAC3)
    PLAIN = 2
    ;; A frame with a shadow.
    ;; Also: altDBoxProc (INSIDEMAC3)
    SHADOW = 3
.endenum

;; The bits of <WindowDefinitionCall::KIND> for a document's window without a box to size it, and for one with a box to
;; zoom it.
NO_SIZE_BOX_BIT = 2
ZOOM_BOX_BIT = 3

;; How many bytes a <ZoomData> has.
ZOOM_DATA_BYTES = 16

;; The fewest lines that a title has, and the lines of its boxes with the lines above and below them.
LEAST_TITLE_LINES = 19
BOX_LINES = 13

;; How far a box's image is from the title's end, and how wide the box is. The one to zoom counts from the right.
CLOSE_BOX_LEFT = 7
BOX_WIDTH = 11
ZOOM_BOX_LEFT = -22

;; How many lines and points a box's image has, and the size box's.
BOX_IMAGE_POINTS = 16

;; How many points around a corner count as the same, and how far a zoomed window is from the screen's edges.
ZOOM_SLACK = 7
ZOOM_MARGIN = 3

;; How many points a title leaves free at each side that has a box, and how far from the title's right end the stripes
;; there start at least, for a box to zoom.
TITLE_BOX_ROOM = 32
ZOOM_BOX_MARGIN = 26

;; How much wider a dialog's frame is than the one of another window.
DIALOG_FRAME = 7

;; How many lines and points a scroll bar and the size box have inside the frame.
SIZE_BOX_POINTS = 14

    .if SE_ROM
    RomBlock 18, WindowDefinition, WatchCursor
    .else
    RomBlock 7, WindowDefinition, DecimalPackage
    .endif

;; Draws a window's frame, finds a point's part, makes its regions, or does what else a <WindowMessage> asks for.
;; In: 4(a7) = the message's parameter, 8(a7) = one of <WindowMessage>, a word, 10(a7) = the window (<WindowRecord>),
;;   14(a7) = the window's kind, a word
;; Out: (a7) = the answer, a long that the caller has made room for, d0-d2, a0 = changed
.proc WindowDefinition
    bra Start
    .dbyt 0
    .byte "WDEF"
    .dbyt 0, 5 ; its number and version
    Start:
    link a6,#WindowDefinitionCall::LOCALS
    movem.l d3-d7/a1-a4,-[a7]

    ; All but the size box is drawn in the Window Manager's port.
    movea.l [a5],a0
    move.l [a0],-[a7]
    .if SE_ROM
    move.l [WMgrPort].w,-[a7]
    Trap SetPort
    .else
    move.l [WMgrPort].w,[a0]
    .endif
    lea [WindowDefinitionCall::ASCENT,a6],a3
    move.l a3,-[a7]
    Trap GetFontInfo
    move.w [a3]+,d7
    add.w [a3]+,d7

    ; The title has an odd number of lines, 19 or more. In a higher one the text is lower.
    addq.w #4,d7
    bset #0,d7
    moveq #LEAST_TITLE_LINES,d1
    cmp.w d1,d7
    bge TitleKnown
    sub.w d7,d1
    lsr.w #1,d1
    add.w d1,[WindowDefinitionCall::ASCENT,a6]
    moveq #LEAST_TITLE_LINES,d7
    TitleKnown:
    move.w d7,[a3]+
    move.w d7,d0
    subi.w #BOX_LINES,d0
    lsr.w #1,d0
    move.w d0,[a3]
    clr.l -[a7]
    Trap NewRgn
    move.l [a7]+,[WindowDefinitionCall::REGION,a6]
    lea [WindowDefinitionCall::PARAMETER,a6],a0
    move.l [a0]+,d3
    move.w [a0]+,d0
    movea.l [a0]+,a3
    move.w [a0]+,d5
    move.w d5,d6
    andi.w #WindowShape::SHADOW,d5
    clr.l [a0]
    add.w d0,d0
    lea [WindowRoutines,pc],a0
    adda.w [WindowRoutines,pc,d0.w],a0
    jsr [a0]
    move.l [WindowDefinitionCall::REGION,a6],-[a7]
    Trap DisposRgn
    Trap SetPort
    movem.l [a7]+,d3-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #WINDOW_DEFINITION_PARAMETERS,a7
    jmp [a0]
.endproc

;; The routines for <WindowMessage>, as offsets from here. Each gets the parameter in D3, the window in A3, the title's
;; lines in D7, <WindowShape> in D5 and the whole of <WindowDefinitionCall::KIND> in D6. A6 is the frame of
;; <WindowDefinitionCall>, for them and for what they call.
WindowRoutines:
    .dbyt DrawWholeFrame - WindowRoutines, HitWindow - WindowRoutines, MakeRegions - WindowRoutines
    .dbyt MakeWindow - WindowRoutines, ForgetWindow - WindowRoutines, DrawGrowing - WindowRoutines
    .dbyt DrawSizeBox - WindowRoutines

;; Makes the two sizes of a window that can be zoomed: <WindowMessage::MAKE>.
.proc MakeWindow
    btst #ZOOM_BOX_BIT,d6
    beq Done
    clr.b [WindowRecord::ZOOMS,a3]
    tst.w [ROM85].w
    bmi Done
    moveq #ZOOM_DATA_BYTES,d0
    Trap NewHandle, CLEAR
    bne Done
    addq.b #1,[WindowRecord::ZOOMS,a3]
    move.l a0,[WindowRecord::DATA,a3]
    movea.l [a0],a4

    ; The whole screen, but for a margin, the menu bar and the title.
    addq.w #ZoomData::STANDARD,a4
    movea.l [a5],a1
    move.l [QuickDrawGlobals::SCREEN + BitMap::BOUNDS,a1],[a4]+
    move.l [QuickDrawGlobals::SCREEN + BitMap::BOUNDS + 4,a1],[a4]+
    moveq #ZOOM_MARGIN,d0
    sub.w d0,-[a4]
    sub.w d0,-[a4]
    add.w d0,-[a4]
    add.w d0,-[a4]
    add.w d7,[a4] ; The menu bar counts as high as the title.
    add.w d7,[a4]
    movea.l [a0],a4

    ;; Gets the content's rectangle on the screen.
    ;; In: a3 = the window, a4 = where to
    ;; Out: d0-d2, a0-a1 = changed
    KeepSize:
    move.l a4,-[a7]
    move.l [DrawingPort::RECTANGLE,a3],[a4]
    move.l [DrawingPort::RECTANGLE + Rectangle::BOTTOM,a3],[Rectangle::BOTTOM,a4]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    neg.w [a7]
    neg.w [2,a7]
    Trap OffsetRect
    Done:
    rts
.endproc

;; Checks whether a window has its zoomed size. If it hasn't, its size becomes its own one.
;; In: a3 = the window
;; Out: zero = set if it has, d0-d2, a0-a2, a4 = changed
.proc IsZoomed
    subq.w #8,a7
    movea.l a7,a4
    bsr MakeWindow::KeepSize
    movea.l [WindowRecord::DATA,a3],a0
    movea.l [a0],a2
    addq.w #ZoomData::STANDARD,a2
    bsr IsNear
    bne NotZoomed
    bsr IsNear
    beq Done
    NotZoomed:
    movea.l [WindowRecord::DATA,a3],a0
    movea.l [a0],a4
    bsr MakeWindow::KeepSize
    moveq #1,d0
    Done:
    addq.w #8,a7
    rts

    ;; Checks whether two points are near each other.
    ;; In: a2 = one, a4 = the other
    ;; Out: zero = set if they are, a2, a4 = after them, d0-d2, a0-a1 = changed
    IsNear:
    move.l [a2],-[a7]
    move.l [a2]+,-[a7]
    move.l a7,-[a7]
    move.l #(-ZOOM_SLACK & $FFFF) << 16 | (-ZOOM_SLACK & $FFFF),-[a7]
    Trap InsetRect
    clr.w -[a7]
    move.l [a4]+,-[a7]
    pea [6,a7] ; The rectangle around the first.
    Trap PtInRect
    subq.b #1,[a7] ; True becomes 0.
    move.b [a7]+,d0
    addq.w #8,a7
    rts
.endproc

;; Checks whether a window has a box to zoom it.
;; In: a3 = the window, d6 = <WindowDefinitionCall::KIND>, a word
;; Out: zero = set if not
;; Keeps: d0-d7, a0-a7
.proc CanZoom
    btst #ZOOM_BOX_BIT,d6
    .if SE_ROM
    beq Done
    .else
    beq.w Done
    .endif
    tst.b [WindowRecord::ZOOMS,a3]
    Done:
    rts
.endproc

;; Gives a window's sizes back: <WindowMessage::DISPOSE>.
.proc ForgetWindow
    bsr CanZoom
    beq Done
    movea.l [WindowRecord::DATA,a3],a0
    Trap DisposHandle
    Done:
    rts
.endproc

;; Draws a window's frame, or inverts one of its boxes: <WindowMessage::DRAW>.
;; In: d3 = 0 for the frame, or <WindowHit::CLOSE_BOX>, or a higher number for the box to zoom it, a word
.proc DrawWholeFrame
    tst.b [WindowRecord::VISIBLE,a3]
    beq.w Done
    cmpi.w #WindowHit::CLOSE_BOX,d3
    bge.w InvertTitleBox
    Trap PenNormal
    tst.w d5
    bne.w DrawOtherFrame

    ; The title's line.
    bsr.w GetTitle
    pea [Scratch8].w
    move.l [a7],-[a7]
    move.l [a7],-[a7]
    Trap FrameRect
    move.l [OneOne].w,-[a7]
    Trap InsetRect
    Trap EraseRect
    bsr.w DrawTitle
    tst.b [WindowRecord::HILITED,a3]

    ; An active window has stripes at both sides of the title, and its boxes. D3 is where the left ones end, and D4
    ; where the right ones start.
    beq.w TitleDone
    pea [Scratch8].w
    move.w #1,-[a7]
    move.w [WindowDefinitionCall::BOX_TOP,a6],-[a7]
    Trap InsetRect
    move.w [Scratch8 + 6].w,-[a7]
    move.w d3,[Scratch8 + 6].w
    move.l [Scratch8].w,d0
    andi.l #7 << 16 | 7,d0
    movea.l [a5],a4
    move.l d0,[QuickDrawGlobals::PATTERN_ORIGIN,a4]
    pea [Scratch8].w
    pea [TitleStripes,pc]
    Trap FillRect
    bsr.w CanZoom
    beq RightKnown
    move.w [a7],d0
    subi.w #ZOOM_BOX_MARGIN,d0
    cmp.w d4,d0
    bge RightKnown
    move.w d0,d4
    RightKnown:
    move.w [a7]+,[Scratch8 + 6].w
    move.w d4,[Scratch8 + 2].w
    pea [Scratch8].w
    pea [TitleStripes,pc]
    Trap FillRect
    clr.l [QuickDrawGlobals::PATTERN_ORIGIN,a4]
    tst.b [WindowRecord::GOES_AWAY,a3]
    beq CheckZoomBox
    bsr.w GetTitle
    lea [CloseBoxImage,pc],a1
    moveq #0,d0
    bsr.w InvertTitleBox::DrawAtLeft
    CheckZoomBox:
    bsr.w CanZoom
    beq TitleDone
    bsr.w GetTitle
    lea [ZoomBoxImage,pc],a1
    moveq #0,d0
    bsr.w InvertTitleBox::DrawAtRight
    TitleDone:
    move.l [OneOne].w,d4

    ;; Draws the frame around the whole window.
    ;; In: d4 = how far the shadow goes, in both words, a3 = the window, d5 = <WindowShape>, a word
    DrawFrame:
    movea.l [WindowRecord::STRUCTURE,a3],a0
    movea.l [a0],a0
    lea [Region::BOX,a0],a4
    sub.w d4,[Rectangle::BOTTOM,a4]
    sub.w d4,[Rectangle::RIGHT,a4]
    move.l a4,-[a7]
    Trap FrameRect
    cmpi.w #WindowShape::SHADOW,d5
    beq HasShadow
    tst.w d5
    bne CheckDialog
    HasShadow:
    bsr.w DrawFrameShadow
    CheckDialog:
    cmpi.w #WindowShape::DIALOG,d5
    bne Restore

    ; A dialog's: the outer line, then white, and the inner frame of two points.
    move.l [a4],[Scratch8].w
    move.l [Rectangle::BOTTOM,a4],[Scratch8 + 4].w
    pea [Scratch8].w
    move.l [a7],-[a7]
    move.l [a7],-[a7]
    move.l [OneOne].w,-[a7]
    Trap InsetRect
    move.l #DIALOG_FRAME << 16 | DIALOG_FRAME,-[a7]
    Trap PenSize
    movea.l [a5],a0
    pea [QuickDrawGlobals::WHITE,a0]
    Trap PenPat
    Trap FrameRect
    movea.l [a5],a0
    pea [QuickDrawGlobals::BLACK,a0]
    Trap PenPat
    move.l #2 << 16 | 2,-[a7]
    move.l [a7],-[a7]
    Trap PenSize
    Trap InsetRect
    pea [Scratch8].w
    Trap FrameRect
    Trap PenNormal
    Restore:
    add.w d4,[Rectangle::BOTTOM,a4]
    add.w d4,[Rectangle::RIGHT,a4]
    Done:
    rts
.endproc

;; The pattern of an active window's title: every other line.
TitleStripes:
    .byte $FF, $00, $FF, $00, $FF, $00, $FF, $00

;; Gets the rectangle of a window's title into <Scratch8>.
;; In: a3 = the window, d7 = the title's lines, a word
;; Out: a0 = <Scratch8>, d0, a1 = changed
;; Keeps: d1-d7, a2-a7
.proc GetTitle
    lea [Scratch8].w,a0
    movea.l [WindowRecord::STRUCTURE,a3],a1
    movea.l [a1],a1
    addq.w #Region::BOX,a1
    move.l [a1]+,[a0]
    move.l [a1],[Rectangle::BOTTOM,a0]
    move.w [a0],d0
    add.w d7,d0
    move.w d0,[Rectangle::BOTTOM,a0]
    subq.w #1,[Rectangle::RIGHT,a0]
    rts
.endproc

;; Inverts the box to close a window, or the one to zoom it.
;; In: zero = set for the one to close it, a3 = the window
.proc InvertTitleBox
    beq CloseBox
    bsr.w CanZoom
    beq Done
    bsr GetTitle
    lea [ZoomBoxPressed,pc],a1
    moveq #Mode::XOR,d0

    ;; Draws the box to zoom a window in its title.
    ;; In: a1 = the image, d0 = the <Mode>, a word, Scratch8 = the title's rectangle, a6 = <WindowDefinitionCall>
    DrawAtRight:
    lea [Scratch8].w,a0
    move.w [Rectangle::RIGHT,a0],[Rectangle::LEFT,a0]
    moveq #ZOOM_BOX_LEFT,d1
    bra DrawBox
    CloseBox:
    bsr GetTitle
    lea [CloseBoxPressed,pc],a1
    moveq #Mode::XOR,d0

    ;; Draws the box to close a window in its title.
    ;; In: a1 = the image, d0 = the <Mode>, a word, Scratch8 = the title's rectangle, a6 = <WindowDefinitionCall>
    DrawAtLeft:
    lea [Scratch8].w,a0
    moveq #CLOSE_BOX_LEFT,d1
    DrawBox:
    add.w d1,[Rectangle::LEFT,a0]
    move.w [WindowDefinitionCall::BOX_TOP,a6],d1
    add.w d1,[a0]
    subq.w #1,[a0]
    move.l [a0]+,[a0]
    moveq #BOX_IMAGE_POINTS,d1
    add.w d1,[a0]+
    add.w d1,[a0]
    move.l #BOX_IMAGE_POINTS << 16 | BOX_IMAGE_POINTS,d1
    bsr.w CopyImage
    Done:
    rts
.endproc

;; Draws the frame of a window without a title.
.proc DrawOtherFrame
    move.l #2 << 16 | 2,d4
    cmpi.w #WindowShape::SHADOW,d5
    beq.w DrawWholeFrame::DrawFrame
    moveq #0,d4
    bra.w DrawWholeFrame::DrawFrame
.endproc

;; Draws a window's title in the middle of its line, or from the box on if it is too long.
;; In: a3 = the window, Scratch8 = the title's rectangle inside the frame, d6 = <WindowDefinitionCall::KIND>, a word,
;;   a6 = <WindowDefinitionCall>
;; Out: d3 = where the stripes at its left end, a word, d4 = where those at its right start, d0-d2, a0-a1 = changed
.proc DrawTitle
    move.w [Scratch8 + 6].w,d4
    move.w d4,d3
    sub.w [Scratch8 + 2].w,d3
    sub.w [WindowRecord::TITLE_WIDTH,a3],d3
    asr.w #1,d3
    moveq #2,d0
    tst.b [WindowRecord::GOES_AWAY,a3]
    beq LeastKnown
    moveq #TITLE_BOX_ROOM,d0
    LeastKnown:
    cmp.w d0,d3
    bge LeftKnown
    move.w d0,d3
    LeftKnown:
    add.w [Scratch8 + 2].w,d3
    move.w d4,-[a7]
    bsr.w CanZoom
    beq RightKnown
    subi.w #TITLE_BOX_ROOM,d4

    ; The text stays inside that, and inside what was drawn in before.
    RightKnown:
    move.l [WindowDefinitionCall::REGION,a6],-[a7]
    move.l [a7],-[a7]
    Trap GetClip
    move.w d4,[Scratch8 + 6].w
    pea [Scratch8].w
    Trap ClipRect
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::CLIP,a0],-[a7]
    move.l [a7],-[a7]
    Trap SectRgn
    move.w [a7]+,[Scratch8 + 6].w
    move.w d3,-[a7]
    move.w [Scratch8].w,d0
    add.w [WindowDefinitionCall::ASCENT,a6],d0
    addq.w #1,d0
    move.w d0,-[a7]
    Trap MoveTo
    movea.l [WindowRecord::TITLE,a3],a0
    move.l [a0],-[a7]
    Trap DrawString
    move.l [WindowDefinitionCall::REGION,a6],-[a7]
    Trap SetClip
    move.w d3,d0
    subq.w #6,d3
    add.w [WindowRecord::TITLE_WIDTH,a3],d0
    cmp.w d4,d0
    bge EndKnown
    move.w d0,d4
    EndKnown:
    addq.w #6,d4
    rts
.endproc

;; The box to zoom a window: 16 points a line.
ZoomBoxImage:
    .dbyt $0000, $0000, $BFFB, $2088, $A08B, $2088, $A08B, $2088
    .dbyt $BF8B, $2008, $A00B, $2008, $BFFB, $0000, $0000, $0000

;; What changes in it while the mouse's button is down on it.
ZoomBoxPressed:
    .dbyt $0000, $0000, $0000, $0180, $09A0, $05C0, $0080, $1CF0
    .dbyt $1F80, $0540, $0920, $0100, $0000, $0000, $0000, $0000

;; The box to close a window.
CloseBoxImage:
    .dbyt $0000, $0000, $BFFB, $2008, $A00B, $2008, $A00B, $2008
    .dbyt $A00B, $2008, $A00B, $2008, $BFFB, $0000, $0000, $0000

;; What changes in it while the mouse's button is down on it.
CloseBoxPressed:
    .dbyt $0000, $0000, $0000, $0100, $0920, $0540, $0000, $1C70
    .dbyt $0000, $0540, $0920, $0100, $0000, $0000, $0000, $0000

;; Finds which part of a window a point is in: <WindowMessage::HIT>.
;; In: d3 = the point, on the screen
.proc HitWindow
    clr.w -[a7]
    move.l d3,-[a7]
    move.l [WindowRecord::CONTENT,a3],-[a7]
    Trap PtInRgn
    tst.b [a7]+
    beq NotContent

    ; In the content. The size box of an active document's window is at its bottom right.
    tst.w d5
    bne Content
    btst #NO_SIZE_BOX_BIT,d6
    bgt Content
    tst.b [WindowRecord::HILITED,a3]
    beq Content
    movea.l [WindowRecord::CONTENT,a3],a0
    movea.l [a0],a0
    move.l [Region::BOX + Rectangle::BOTTOM,a0],d0
    moveq #SIZE_BOX_POINTS,d4
    sub.w d4,d0
    cmp.w d0,d3
    blt Content
    swap d0
    sub.w d4,d0
    swap d3
    cmp.w d0,d3
    blt Content
    moveq #WindowHit::SIZE_BOX,d0
    bra.w Answer
    Content:
    moveq #WindowHit::CONTENT,d0
    .if SE_ROM
    bra Answer
    .else
    bra.w Answer
    .endif
    NotContent:
    tst.w d5
    .if SE_ROM
    bne Nothing
    .else
    bne.w Nothing
    .endif
    bsr.w GetTitle
    clr.w -[a7]
    move.l d3,-[a7]
    move.l a0,-[a7]
    Trap PtInRect
    tst.b [a7]+
    beq Nothing
    tst.b [WindowRecord::HILITED,a3]
    beq Drag

    ; In the title of a document's window. The boxes are only in an active one's.
    move.l d3,d0
    swap d0
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::TOP,a3],d0
    sub.w [DrawingPort::RECTANGLE + Rectangle::TOP,a3],d0
    add.w [WindowDefinitionCall::BOX_TOP,a6],d0
    bpl Drag
    addi.w #BOX_WIDTH,d0
    bmi Drag
    tst.b [WindowRecord::GOES_AWAY,a3]
    beq CheckZoom
    move.l d3,d0
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],d0
    sub.w [DrawingPort::RECTANGLE + Rectangle::LEFT,a3],d0
    cmpi.w #CLOSE_BOX_LEFT + BOX_WIDTH,d0
    bgt CheckZoom
    subq.w #CLOSE_BOX_LEFT + 1,d0
    bmi Drag
    moveq #WindowHit::CLOSE_BOX,d0
    bra Answer
    CheckZoom:
    bsr.w CanZoom
    beq Drag
    move.w d3,d0
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],d0
    sub.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a3],d0
    cmpi.w #(ZOOM_BOX_LEFT + 3) & $FFFF,d0
    blt Drag
    cmpi.w #(ZOOM_BOX_LEFT + 2 + BOX_WIDTH) & $FFFF,d0
    bgt Drag
    bsr.w IsZoomed
    beq Zoomed
    moveq #WindowHit::ZOOM_OUT,d0
    bra Answer
    Zoomed:
    moveq #WindowHit::ZOOM_IN,d0
    bra Answer
    Drag:
    moveq #WindowHit::DRAG,d0
    Answer:
    move.l d0,[WindowDefinitionCall::ANSWER,a6]
    Nothing:
    rts
.endproc

;; Makes the regions of a window's content and of the whole window: <WindowMessage::REGIONS>.
.proc MakeRegions
    bsr.w CanZoom
    beq SizeKept
    bsr.w IsZoomed
    SizeKept:
    lea [Scratch8].w,a0
    move.l a0,-[a7]
    move.l [DrawingPort::RECTANGLE + Rectangle::TOP,a3],[a0]+
    move.l [DrawingPort::RECTANGLE + Rectangle::BOTTOM,a3],[a0]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    neg.w [a7]
    neg.w [2,a7]
    Trap OffsetRect
    move.l [WindowRecord::CONTENT,a3],-[a7]
    pea [Scratch8].w
    Trap RectRgn

    ; The whole: a line around the content, the title's, and the shadow, a second rectangle further down and to the
    ; right.
    move.l #2 << 16 | 2,d4
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    pea [Scratch8].w
    move.l [a7],-[a7]
    move.l [MinusOne].w,-[a7]
    Trap InsetRect
    tst.w d5
    bne NotDocument
    move.w d7,d0 ; The title. Its shadow is a point.
    subq.w #1,d0
    sub.w d0,[Scratch8].w
    lsr.l #1,d4
    MakeWhole:
    Trap RectRgn
    tst.w d5
    beq AddShadow
    cmpi.w #WindowShape::SHADOW,d5
    bne Done
    AddShadow:
    move.l [WindowDefinitionCall::REGION,a6],-[a7]
    pea [Scratch8].w
    move.l [a7],-[a7]
    move.l d4,-[a7]
    Trap OffsetRect
    Trap RectRgn
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    move.l [WindowDefinitionCall::REGION,a6],-[a7]
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Trap UnionRgn
    Done:
    rts
    NotDocument:
    cmpi.w #WindowShape::DIALOG,d5
    bne MakeWhole
    pea [Scratch8].w
    move.l #(-DIALOG_FRAME & $FFFF) << 16 | (-DIALOG_FRAME & $FFFF),-[a7]
    Trap InsetRect
    bra MakeWhole
.endproc

;; Draws a window's outline while it is sized, with the lines of its title and its scroll bars: <WindowMessage::GROW>.
;; In: d3 = the address of the content's rectangle on the screen
.proc DrawGrowing
    move.l d3,-[a7]
    move.l [MinusOne].w,-[a7]
    Trap InsetRect
    movea.l d3,a3

    ; The rectangle is changed for the title, and changed back.
    move.l [a3],-[a7]
    move.w d7,d0
    subq.w #1,d0
    sub.w d0,[a3]
    move.l d3,-[a7]
    Trap FrameRect

    ; The line above the bottom scroll bar.
    move.w [Rectangle::LEFT,a3],-[a7]
    move.w [Rectangle::BOTTOM,a3],-[a7]
    subi.w #SIZE_BOX_POINTS + 2,[a7]
    move.l [a7],-[a7]
    Trap MoveTo
    move.w [Rectangle::RIGHT,a3],[2,a7]
    Trap LineTo

    ; The line under the title.
    move.l [a7],[a3]
    move.l [a7],-[a7]
    Trap MoveTo
    move.w [Rectangle::RIGHT,a3],[2,a7]
    Trap LineTo

    ; The line at the left of the right scroll bar.
    move.w [Rectangle::RIGHT,a3],-[a7]
    subi.w #SIZE_BOX_POINTS + 2,[a7]
    move.w [a3],-[a7]
    move.l [a7],-[a7]
    Trap MoveTo
    move.w [Rectangle::BOTTOM,a3],[a7]
    Trap LineTo
    move.l d3,-[a7]
    move.l [OneOne].w,-[a7]
    Trap InsetRect
    rts
.endproc

;; Draws a shadow at the right and at the bottom of a rectangle.
;; In: a4 = the rectangle, d4 = the shadow's width, in both words
;; Out: d0-d2, a0-a1 = changed
.proc DrawFrameShadow
    move.l d4,-[a7]
    Trap PenSize
    move.w [Rectangle::RIGHT,a4],d0
    move.w d0,-[a7]
    move.w [a4],-[a7]
    add.w d4,[a7]
    move.w d0,-[a7]
    move.w [Rectangle::BOTTOM,a4],d0
    move.w d0,-[a7]
    move.w [Rectangle::LEFT,a4],-[a7]
    add.w d4,[a7]
    move.w d0,-[a7]
    Trap MoveTo
    Trap LineTo
    Trap LineTo
    Trap PenNormal
    rts
.endproc

;; Draws a box's image into the port in use.
;; In: a1 = the image, two bytes a line, d1 = its lines and its points, d0 = the <Mode>, a word, Scratch8 = the
;;   rectangle for it
;; Out: d0-d2, a0-a1 = changed
.proc CopyImage
    lea [IconImage].w,a0
    move.l a1,[a0]+
    move.w #2,[a0]+
    clr.l [a0]+
    move.l d1,[a0]
    pea [IconImage].w
    movea.l [a7],a0
    movea.l [a5],a1
    movea.l [a1],a1
    pea [DrawingPort::BITS,a1]
    pea [BitMap::BOUNDS,a0]
    pea [Scratch8].w
    move.w d0,-[a7]
    clr.l -[a7]
    Trap CopyBits
    rts
.endproc

;; Draws the size box in a window, or clears its place in one that isn't active, with the scroll bars' lines:
;; <WindowMessage::SIZE_BOX>.
.proc DrawSizeBox
    .if SE_ROM
    movea.l [a5],a0
    move.l [a0],-[a7]
    .endif
    move.l a3,-[a7]
    Trap SetPort
    lea [Scratch8].w,a4
    move.l [DrawingPort::RECTANGLE + Rectangle::BOTTOM,a3],[Rectangle::BOTTOM,a4]
    move.l [Rectangle::BOTTOM,a4],[a4]
    subi.w #SIZE_BOX_POINTS + 1,[a4]
    subi.w #SIZE_BOX_POINTS + 1,[Rectangle::LEFT,a4]
    tst.b [WindowRecord::HILITED,a3]
    beq Inactive
    lea [SizeBoxImage,pc],a1
    moveq #0,d0
    move.l #BOX_IMAGE_POINTS << 16 | BOX_IMAGE_POINTS,d1
    bsr CopyImage
    DrawLines:
    move.w [Rectangle::LEFT,a4],-[a7]
    move.w [a7],-[a7]
    move.w [DrawingPort::RECTANGLE + Rectangle::TOP,a3],-[a7]
    Trap MoveTo
    move.w [DrawingPort::RECTANGLE + Rectangle::BOTTOM,a3],-[a7]
    Trap LineTo
    move.w [DrawingPort::RECTANGLE + Rectangle::LEFT,a3],-[a7]
    move.w [a4],-[a7]
    Trap MoveTo
    move.w [DrawingPort::RECTANGLE + Rectangle::RIGHT,a3],-[a7]
    move.w [a4],-[a7]
    Trap LineTo
    .if SE_ROM
    Trap SetPort
    .endif
    rts
    Inactive:
    pea [Scratch8].w
    Trap EraseRect
    bra DrawLines
.endproc

;; The size box: 16 points a line.
SizeBoxImage:
    .dbyt $0000, $0000, $0000, $1FE0, $1020, $103E, $1022, $1022
    .dbyt $1022, $1022, $1FE2, $0402, $0402, $0402, $07FE, $0000
