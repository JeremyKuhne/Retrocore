; retrocore: style=strict
;; Macintosh SE ROM: the definition procedure for windows with round corners ($43920A-$4395A3)
;;
;; The resource 'WDEF' 1, version 4. The Window Manager calls it with a <WindowMessage>. Such a window has a title and
;; maybe a close box, and no size box. While it is active, its title is white on black.
;;
;; The Macintosh Plus has this in its System file. *Inside Macintosh*, Volume III (INSIDEMAC3), describes the windows.

;; The stack's locals are those of <WindowDefinitionCall> from <WindowDefinitionCall::ASCENT> on.
ROUNDED_WINDOW_LOCALS = WindowDefinitionCall::ASCENT

;; How far the close box's image is from the title's end, and how far a title stays from there at least.
ROUNDED_BOX_LEFT = 8
ROUNDED_TITLE_LEFT = 28

;; How many lines of a rectangle are made square again where its corners aren't to be round.
SQUARE_LINES = 8

;; The parameters of <MakeRoundRegion>, from A6.
.enum RoundRegionCall
    ;; Not 0 if the bottom corners are to be round: a word.
    ROUND_BOTTOM = 8
    ;; Not 0 if the top ones are: a word.
    ROUND_TOP = 10
    ;; The corners' height and width.
    CORNERS = 12
    ;; The rectangle's address.
    BOUNDS = 16
    ;; The region.
    REGION = 20
.endenum

    RomBlock 17, RoundedWindowDefinition, WindowDefinition

;; Draws a window's frame, finds a point's part, or makes the window's regions. The other messages of <WindowMessage> do
;; nothing.
;; In: 4(a7) = the message's parameter, 8(a7) = one of <WindowMessage>, a word, 10(a7) = the window (<WindowRecord>),
;;   14(a7) = the window's kind, a word
;; Out: a7 = without the parameters, (a7) = the answer, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc RoundedWindowDefinition
    bra Start
    .dbyt 0
    .byte "WDEF"
    .dbyt 1, 4 ; its number and version
    Start:
    link a6,#ROUNDED_WINDOW_LOCALS
    movem.l d3-d5/a3-a4,-[a7]
    movea.l [a5],a0
    move.l [a0],-[a7]
    move.l [WMgrPort].w,-[a7]
    Trap SetPort

    ; The title's lines, as in <WindowDefinition>.
    lea [WindowDefinitionCall::ASCENT,a6],a3
    move.l a3,-[a7]
    Trap GetFontInfo
    move.w [a3]+,d0
    add.w [a3]+,d0
    addq.w #4,d0
    bset #0,d0
    moveq #LEAST_TITLE_LINES,d1
    cmp.w d1,d0
    bge TitleKnown
    sub.w d0,d1
    lsr.w #1,d1
    add.w d1,[WindowDefinitionCall::ASCENT,a6]
    moveq #LEAST_TITLE_LINES,d0
    TitleKnown:
    move.w d0,[a3]+
    subi.w #BOX_LINES,d0
    lsr.w #1,d0
    move.w d0,[a3]
    lea [WindowDefinitionCall::PARAMETER,a6],a0
    move.l [a0]+,d3
    move.w [a0]+,d0
    movea.l [a0]+,a3

    ; D5 is where the corners' size is in <GetCorners::CornerSizes>. *Inside Macintosh* gives each of the kinds from 0
    ; to 7 its own size, but this doesn't look at the lowest bit: kinds 2 and 3 have the size that is listed for 1.
    move.w [a0]+,d5
    lsr.w #1,d5
    asl.w #2,d5
    clr.l [a0]
    cmpi.w #WindowMessage::MAKE,d0
    bge Done
    asl.w #2,d0
    jsr [RoundedWindowRoutines,pc,d0.w]
    Done:
    Trap SetPort
    movem.l [a7]+,d3-d5/a3-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #WINDOW_DEFINITION_PARAMETERS,a7
    jmp [a0]
.endproc

;; Goes to the routine for one of the first three of <WindowMessage>, 4 bytes each. Each gets the parameter in D3, the
;; window in A3, and in D5 where its corners' size is in <GetCorners::CornerSizes>, a word. A6 is the frame of
;; <WindowDefinitionCall>, for them and for what they call.
.proc RoundedWindowRoutines
    bra.w DrawRoundedFrame
    bra.w HitRoundedWindow
    bra.w MakeRoundedRegions
.endproc

;; The end of <DrawRoundedFrame> for a hidden window.
.proc LeaveRoundedFrame
    rts
.endproc

;; Draws a window's frame, or inverts its close box: <WindowMessage::DRAW>.
;; In: d3 = <WindowHit::CLOSE_BOX>, or another number for the frame, a word
.proc DrawRoundedFrame
    tst.b [WindowRecord::VISIBLE,a3]
    beq LeaveRoundedFrame
    cmpi.w #WindowHit::CLOSE_BOX,d3
    beq.w GetRoundedTitle::InvertCloseBox

    ; The title, with round corners at its top. A4 is its region.
    lea [Scratch8].w,a0
    movea.l [WindowRecord::STRUCTURE,a3],a1
    movea.l [a1],a1
    addq.w #Region::BOX,a1
    move.l [a1]+,[a0]+
    move.l [a1],[a0]
    move.w [-Rectangle::BOTTOM,a0],d0
    add.w [WindowDefinitionCall::TITLE_LINES,a6],d0
    move.w d0,[a0]
    clr.l -[a7]
    Trap NewRgn
    movea.l [a7],a4
    pea [Scratch8].w
    bsr.w GetCorners
    move.l d0,-[a7]
    st -[a7]
    clr.w -[a7]
    bsr.w MakeRoundRegion
    move.l a4,-[a7]
    Trap FrameRgn
    move.l a4,-[a7]
    move.l [OneOne].w,-[a7]
    Trap InsetRgn
    move.l a4,-[a7]
    Trap EraseRgn
    bsr.w DrawRoundedTitle
    tst.b [WindowRecord::HILITED,a3]
    beq TitleDone
    tst.b [WindowRecord::GOES_AWAY,a3]
    beq Invert
    moveq #Mode::COPY,d1
    lea [RoundedBoxImages,pc],a1
    bsr GetRoundedTitle::DrawCloseBox
    Invert:
    subq.w #1,[Scratch8 + Rectangle::BOTTOM].w
    pea [Scratch8].w
    Trap InverRect
    TitleDone:
    move.l a4,-[a7]
    Trap DisposRgn
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Trap FrameRgn
    rts
.endproc

;; Finds a window's title, without its last column.
;; In: a3 = the window, a6 = the frame of <WindowDefinitionCall>
;; Out: Scratch8 = its rectangle, a0 = <Scratch8>, d0, a1 = changed
;; Keeps: d1-d7, a2-a7
.proc GetRoundedTitle
    lea [Scratch8].w,a0
    movea.l [WindowRecord::STRUCTURE,a3],a1
    movea.l [a1],a1
    addq.w #Region::BOX,a1
    move.l [a1]+,[a0]
    move.l [a1],[Rectangle::BOTTOM,a0]
    move.w [a0],d0
    add.w [WindowDefinitionCall::TITLE_LINES,a6],d0
    move.w d0,[Rectangle::BOTTOM,a0]
    subq.w #1,[Rectangle::RIGHT,a0]
    rts

    ;; Inverts the points in the close box that change while it is pressed.
    ;; In: a3 = the window, a6 = the frame of <WindowDefinitionCall>
    InvertCloseBox:
    bsr GetRoundedTitle
    lea [RoundedBoxImages,pc],a1
    adda.w #ROUNDED_BOX_BYTES,a1
    moveq #Mode::XOR,d1

    ;; Draws an image over the close box.
    ;; In: a1 = the image, d1 = the <Mode>, a word, Scratch8 = the title's rectangle, a3 = the window,
    ;;   a6 = the frame of <WindowDefinitionCall>
    ;; Out: Scratch8 = as after <GetRoundedTitle>, d0-d2, a0-a1 = changed
    DrawCloseBox:
    lea [Scratch8].w,a0
    move.w [WindowDefinitionCall::BOX_TOP,a6],d0
    add.w d0,[a0]
    subq.w #1,[a0]
    addq.w #ROUNDED_BOX_LEFT,[Rectangle::LEFT,a0]
    move.l [a0]+,[a0]
    moveq #BOX_IMAGE_POINTS,d0
    add.w d0,[a0]+
    add.w d0,[a0]
    move.w d1,d0
    move.l #BOX_IMAGE_POINTS << 16 | BOX_IMAGE_POINTS,d1
    bsr CopyRoundedImage
    bsr GetRoundedTitle
    rts
.endproc

;; Draws a box's image into the port in use.
;; In: a1 = the image, two bytes a line and 16 lines, d0 = the <Mode>, a word, Scratch8 = the rectangle for it
;; Out: d0-d2, a0-a1 = changed
.proc CopyRoundedImage
    lea [IconImage].w,a0
    move.l a1,[a0]
    move.w #2,[BitMap::ROW_BYTES,a0]
    move.l #BOX_IMAGE_POINTS << 16 | BOX_IMAGE_POINTS,[BitMap::BOUNDS + Rectangle::BOTTOM,a0]
    move.l a0,-[a7]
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

;; Writes a window's title into the middle of its line, but not over the close box.
;; In: a3 = the window, a6 = the frame of <WindowDefinitionCall>
;; Out: Scratch8 = as after <GetRoundedTitle>, d0-d3, a0-a1 = changed
.proc DrawRoundedTitle
    bsr.w GetRoundedTitle
    move.w [Scratch8 + Rectangle::RIGHT].w,d3
    sub.w [Scratch8 + Rectangle::LEFT].w,d3
    sub.w [WindowRecord::TITLE_WIDTH,a3],d3
    asr.w #1,d3
    tst.b [WindowRecord::GOES_AWAY,a3]
    beq LeftKnown
    tst.w d3
    bmi TooLong
    cmpi.w #ROUNDED_TITLE_LEFT,d3
    bgt LeftKnown
    TooLong:
    moveq #ROUNDED_TITLE_LEFT,d3
    LeftKnown:
    add.w [Scratch8 + Rectangle::LEFT].w,d3
    move.w d3,-[a7]
    move.w [Scratch8].w,d0
    add.w [WindowDefinitionCall::ASCENT,a6],d0
    addq.w #2,d0
    move.w d0,-[a7]
    Trap MoveTo
    movea.l [WindowRecord::TITLE,a3],a0
    move.l [a0],-[a7]
    Trap DrawString
    rts
.endproc

;; Gets the size of the window's corners.
;; In: d5 = where it is in <GetCorners::CornerSizes>, a word
;; Out: d0 = the corners' height and width
;; Keeps: d1-d7, a0-a7
.proc GetCorners
    move.l [CornerSizes,pc,d5.w],d0
    rts

    ;; The sizes: height and width.
    CornerSizes:
    .dbyt 16, 16, 4, 4, 6, 6, 8, 8, 10, 10, 12, 12, 20, 20, 24, 24
.endproc

;; Makes a region out of a rectangle with round corners at the top, at the bottom, or both.
;; In: 4(a7) = the parameters of <RoundRegionCall>
;; Out: a7 = without them, d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a6
.proc MakeRoundRegion
    link a6,#0
    move.l a3,-[a7]
    tst.l [RoundRegionCall::ROUND_BOTTOM,a6] ; And the other one.
    beq Square
    tst.l [RoundRegionCall::CORNERS,a6]
    bne Round
    Square:
    move.l [RoundRegionCall::REGION,a6],-[a7]
    move.l [RoundRegionCall::BOUNDS,a6],-[a7]
    Trap RectRgn
    bra Done
    Round:
    Trap HidePen
    Trap OpenRgn
    move.l [RoundRegionCall::BOUNDS,a6],-[a7]
    move.l [RoundRegionCall::CORNERS,a6],-[a7]
    Trap FrameRoundRect
    move.l [RoundRegionCall::REGION,a6],-[a7]
    Trap CloseRgn
    Trap ShowPen

    ; The first or the last lines are added whole where the corners are to be square.
    movea.l [RoundRegionCall::BOUNDS,a6],a0
    tst.w [RoundRegionCall::ROUND_BOTTOM,a6]
    bne BottomDone
    move.w [Rectangle::BOTTOM,a0],d1
    move.w d1,d0
    subq.w #SQUARE_LINES,d0
    bra AddLines
    BottomDone:
    tst.w [RoundRegionCall::ROUND_TOP,a6]
    bne Done
    move.w [a0],d0
    move.w d0,d1
    addq.w #SQUARE_LINES,d1
    AddLines:
    lea [ToolScratch].w,a1
    move.w d0,[a1]+
    move.w [Rectangle::LEFT,a0],[a1]+
    move.w d1,[a1]+
    move.w [Rectangle::RIGHT,a0],[a1]
    clr.l -[a7]
    Trap NewRgn
    movea.l [a7],a3
    pea [ToolScratch].w
    Trap RectRgn
    move.l [RoundRegionCall::REGION,a6],-[a7]
    move.l a3,-[a7]
    move.l [RoundRegionCall::REGION,a6],-[a7]
    Trap UnionRgn
    move.l a3,-[a7]
    Trap DisposRgn
    Done:
    movea.l [a7]+,a3
    unlk a6
    movea.l [a7]+,a0
    adda.w #RoundRegionCall::REGION + 4 - RoundRegionCall::ROUND_BOTTOM,a7
    jmp [a0]
.endproc

;; Finds which part of a window a point is in: <WindowMessage::HIT>. The answer is <WindowHit::CONTENT>,
;; <WindowHit::DRAG> or <WindowHit::CLOSE_BOX>, or 0.
;; In: d3 = the point, on the screen
.proc HitRoundedWindow
    moveq #16,d4 ; Nothing uses it.
    clr.w -[a7]
    move.l d3,-[a7]
    move.l [WindowRecord::CONTENT,a3],-[a7]
    Trap PtInRgn
    tst.b [a7]+
    beq NotContent
    moveq #WindowHit::CONTENT,d0
    bra Answer
    NotContent:
    clr.w -[a7]
    move.l d3,-[a7]
    move.l [WindowRecord::STRUCTURE,a3],-[a7]
    Trap PtInRgn
    tst.b [a7]+
    beq Done

    ; The title is over the content: the content's box is moved up for the check, and back.
    clr.w -[a7]
    move.l d3,-[a7]
    movea.l [WindowRecord::CONTENT,a3],a4
    movea.l [a4],a4
    addq.w #Region::BOX,a4
    move.w [WindowDefinitionCall::TITLE_LINES,a6],d0
    sub.w d0,[a4]
    move.l a4,-[a7]
    Trap PtInRect
    move.w [WindowDefinitionCall::TITLE_LINES,a6],d0
    add.w d0,[a4]
    tst.b [a7]+
    beq Done
    tst.b [WindowRecord::GOES_AWAY,a3]
    beq Drag
    tst.b [WindowRecord::HILITED,a3]
    beq Drag
    move.w d3,d0
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::LEFT,a3],d0
    sub.w [DrawingPort::RECTANGLE + Rectangle::LEFT,a3],d0
    cmpi.w #CLOSE_BOX_LEFT + BOX_WIDTH,d0
    bgt Drag
    subq.w #CLOSE_BOX_LEFT + 1,d0
    bmi Drag
    move.l d3,d0
    swap d0
    add.w [DrawingPort::BITS + BitMap::BOUNDS + Rectangle::TOP,a3],d0
    sub.w [DrawingPort::RECTANGLE + Rectangle::TOP,a3],d0
    add.w [WindowDefinitionCall::BOX_TOP,a6],d0
    bpl Drag
    addi.w #BOX_WIDTH,d0
    bmi Drag
    moveq #WindowHit::CLOSE_BOX,d0
    bra Answer
    Drag:
    moveq #WindowHit::DRAG,d0
    Answer:
    move.l d0,[WindowDefinitionCall::ANSWER,a6]
    Done:
    rts
.endproc

;; Makes the regions of a window's content and of the whole window: <WindowMessage::REGIONS>. The content's top corners
;; are square.
.proc MakeRoundedRegions
    lea [Scratch8].w,a0
    move.l a0,-[a7]
    move.l [DrawingPort::RECTANGLE + Rectangle::TOP,a3],[a0]+
    move.l [DrawingPort::RECTANGLE + Rectangle::BOTTOM,a3],[a0]
    move.l [DrawingPort::BITS + BitMap::BOUNDS,a3],-[a7]
    neg.w [2,a7]
    neg.w [a7]
    Trap OffsetRect
    movea.l [WindowRecord::CONTENT,a3],a0
    clr.w d1
    bsr MakeIt
    pea [Scratch8].w
    move.l [MinusOne].w,-[a7]
    Trap InsetRect
    move.w [WindowDefinitionCall::TITLE_LINES,a6],d0
    subq.w #1,d0
    sub.w d0,[Scratch8].w
    moveq #1,d1
    movea.l [WindowRecord::STRUCTURE,a3],a0

    ;; Makes a region with round corners at the bottom.
    ;; In: a0 = the region, d1 = not 0 for round corners at the top, a word, Scratch8 = the rectangle
    MakeIt:
    move.l a0,-[a7]
    pea [Scratch8].w
    bsr.w GetCorners
    move.l d0,-[a7]
    move.w d1,-[a7]
    st -[a7]
    bsr.w MakeRoundRegion
    rts
.endproc

;; The images of the close box: 16 points a line. The second has what is inverted while it is pressed.
RoundedBoxImages:
    .dbyt $0000, $0000, $7FF0, $4010, $4010, $4010, $4010, $4010
    .dbyt $4010, $4010, $4010, $4010, $7FF0, $0000, $0000, $0000
    .dbyt $0000, $0000, $7FF0, $4210, $5250, $4A90, $4010, $5DD0
    .dbyt $4010, $4A90, $5250, $4210, $7FF0, $0000, $0000, $0000

;; How many bytes each has.
ROUNDED_BOX_BYTES = 32
