; retrocore: style=strict
;; Macintosh SE ROM: the scroll bars' definition procedure ($437D52-$43824B)
;;
;; The resource 'CDEF' 1, version 2. The Control Manager calls it with a <ControlMessage>. A scroll bar that is wider
;; than it is high lies, and one that isn't stands. It has an arrow at each end, as long as the bar is thick, and
;; between them a gray area with a box that shows the value (<PlaceValueBox>). <ControlRecord::DATA> has the box's
;; region.
;;
;; The Macintosh Plus has this in its System file. *Inside Macintosh*, Volume III (INSIDEMAC3), describes the controls.

;; The parts of a scroll bar, besides <VALUE_PART>.
.enum ScrollBarPart
    ;; The arrow at the top or at the left.
    ;; Also: inUpButton (INSIDEMAC3)
    START_ARROW = 20
    ;; The arrow at the bottom or at the right.
    ;; Also: inDownButton (INSIDEMAC3)
    END_ARROW = 21
    ;; The gray area before the box.
    ;; Also: inPageUp (INSIDEMAC3)
    BEFORE_BOX = 22
    ;; The gray area after the box.
    ;; Also: inPageDown (INSIDEMAC3)
    AFTER_BOX = 23
.endenum

;; The variation of a scroll bar without a box and a gray area.
ONLY_ARROWS = 1

;; The number of the gray area's pattern, a 'PAT ' resource.
SCROLL_BAR_PATTERN = 17

;; How far the mouse may leave a scroll bar sideways while it drags the box, and how far it may leave the gray area
;; along the bar, where the outline waits at the end. Further away the outline disappears, and the box stays where it
;; was if the button is let go there.
DRAG_LIMIT_POINTS = 24
DRAG_SLOP_POINTS = 128

;; How many lines and points an arrow's image has, and how many bytes.
ARROW_POINTS = 16
ARROW_BYTES = ARROW_POINTS * 2

    RomBlock 12, ScrollBarDefinition, KeyCharacterMap

;; Draws a scroll bar, finds a point's part, makes its region, or does what else a <ControlMessage> asks for.
;; In: 4(a7) = the message's parameter, 8(a7) = one of <ControlMessage>, a word, 10(a7) = the control's handle, 14(a7) =
;;   its variation, a word
;; Out: a7 = without the parameters, (a7) = the answer, a long that the caller has made room for
;; Keeps: d3-d7, a2-a6
.proc ScrollBarDefinition
    bra Start
    .dbyt 0
    .byte "CDEF"
    .dbyt 1, 2 ; its number and version
    Start:
    link a6,#ControlDefinitionCall::LOCALS
    movem.l d3-d6/a1-a4,-[a7]
    pea [ControlDefinitionCall::PEN,a6]
    Trap GetPenState
    Trap PenNormal
    lea [ControlDefinitionCall::PARAMETER,a6],a0
    move.l [a0]+,d3
    move.w [a0]+,d0
    movea.l [a0]+,a3
    move.w [a0]+,d6
    clr.l [a0]
    movea.l [a3],a0
    add.w d0,d0
    lea [ScrollBarRoutines,pc],a1
    adda.w [0,a1,d0.w],a1
    jsr [a1]
    pea [ControlDefinitionCall::PEN,a6]
    Trap SetPenState
    movem.l [a7]+,d3-d6/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #CONTROL_DEFINITION_PARAMETERS,a7
    jmp [a0]
.endproc

;; The routines for <ControlMessage>, as offsets from here. Each gets the parameter in D3, the variation in D6, the
;; control's handle in A3, and its record in A0. A6 is the frame of <ControlDefinitionCall>, for them and for what they
;; call. The last two do nothing: the Control Manager drags the box.
ScrollBarRoutines:
    .dbyt DrawScrollBar - ScrollBarRoutines, HitScrollBar - ScrollBarRoutines, MakeBarRegion - ScrollBarRoutines
    .dbyt MakeScrollBar - ScrollBarRoutines, ForgetScrollBar - ScrollBarRoutines, SetBarValue - ScrollBarRoutines
    .dbyt GetDragLimits - ScrollBarRoutines, IsPartDrawn::Done - ScrollBarRoutines
    .dbyt IsPartDrawn::Done - ScrollBarRoutines

;; The arrow to the right, plain and pressed. After it come the ones down, in <StartArrowImages>, as <DrawArrow>
;; expects.
EndArrowImages:
    .dbyt $FFFF, $8081, $80C1, $80A1, $8F91, $8809, $8805, $8803
    .dbyt $8805, $8809, $8F91, $80A1, $80C1, $8081, $8001, $FFFF
    .dbyt $FFFF, $8081, $80C1, $80E1, $8FF1, $8FF9, $8FFD, $8FFF
    .dbyt $8FFD, $8FF9, $8FF1, $80E1, $80C1, $8081, $8001, $FFFF

;; The arrow to the left, plain and pressed, the one down, and the one up.
StartArrowImages:
    .dbyt $FFFF, $8101, $8301, $8501, $89F1, $9011, $A011, $C011
    .dbyt $A011, $9011, $89F1, $8501, $8301, $8101, $8001, $FFFF
    .dbyt $FFFF, $8101, $8301, $8701, $8FF1, $9FF1, $BFF1, $FFF1
    .dbyt $BFF1, $9FF1, $8FF1, $8701, $8301, $8101, $8001, $FFFF
    .dbyt $FFFF, $8001, $8001, $8FE1, $8821, $8821, $8821, $F83D
    .dbyt $A009, $9011, $8821, $8441, $8281, $8101, $8001, $FFFF
    .dbyt $FFFF, $8001, $8001, $8FE1, $8FE1, $8FE1, $8FE1, $FFFD
    .dbyt $BFF9, $9FF1, $8FE1, $87C1, $8381, $8101, $8001, $FFFF
    .dbyt $FFFF, $8001, $8101, $8281, $8441, $8821, $9011, $A009
    .dbyt $F83D, $8821, $8821, $8821, $8FE1, $8001, $8001, $FFFF
    .dbyt $FFFF, $8001, $8101, $8381, $87C1, $8FE1, $9FF1, $BFF9
    .dbyt $FFFD, $8FE1, $8FE1, $8FE1, $8FE1, $8001, $8001, $FFFF

;; Draws a scroll bar or one of its parts: <ControlMessage::DRAW>.
;; In: d3 = the part, or 0 or 255 for the whole
.proc DrawScrollBar
    tst.b [ControlRecord::VISIBLE,a0]
    beq.w IsPartDrawn::Done
    cmpi.b #INACTIVE_CONTROL,d3
    bne PartKnown
    moveq #0,d3
    PartKnown:
    move.b [ControlRecord::HILITED,a0],d4

    ; The arrow at the start.
    bsr.w CopyBarRectangle
    bsr.w GetBarAxis
    move.w [0,a1,d0.w],d1
    add.w d2,d1
    move.w d1,[Rectangle::BOTTOM,a1,d0.w]
    lea [StartArrowImages,pc],a1
    moveq #ScrollBarPart::START_ARROW,d1
    movem.w d0/d2,-[a7]
    bsr IsPartDrawn
    bne StartDrawn
    bsr.w DrawArrow

    ; The arrow at the end.
    StartDrawn:
    bsr.w CopyBarRectangle
    movem.w [a7]+,d0/d2
    move.w [Rectangle::BOTTOM,a1,d0.w],d1
    sub.w d2,d1
    move.w d1,[0,a1,d0.w]
    lea [EndArrowImages,pc],a1
    moveq #ScrollBarPart::END_ARROW,d1
    bsr IsPartDrawn
    bne EndDrawn
    bsr.w DrawArrow

    ; The gray area, which is white if the bar has nothing to show, and the box in it.
    EndDrawn:
    cmpi.w #ONLY_ARROWS,d6
    beq.w DrawValueBox::DrawFrame
    move.w #VALUE_PART,d1
    bsr IsPartDrawn
    bne IsPartDrawn::Done
    bsr.w CopyBarRectangle
    move.l a1,-[a7]
    bsr.w GetBarPattern
    move.l a0,-[a7]
    bsr HasValueBox
    bne PatternKnown
    movea.l [a5],a0
    lea [QuickDrawGlobals::WHITE,a0],a0
    move.l a0,[a7]
    PatternKnown:
    lea [Scratch8].w,a1
    movea.l a1,a0
    bsr GetBarAxis
    swap d2
    move.w #1,d2
    tst.w d0
    beq InsetKnown
    swap d2
    InsetKnown:
    move.l a1,-[a7]
    move.l d2,-[a7]
    Trap InsetRect
    Trap FillRect
    bra DrawValueBox
.endproc

;; Checks whether a part is to be drawn.
;; In: d1 = the part, a word, d3 = the one that is asked for, or 0 for all, a word
;; Out: zero = set if it is
;; Keeps: d0-d7, a0-a7
.proc IsPartDrawn
    tst.w d3
    beq Done
    cmp.w d1,d3
    Done:
    rts
.endproc

;; Checks whether a scroll bar has a box: whether it can be used and has more than one setting.
;; In: a3 = the control's handle
;; Out: zero = set if not, a0 = the <ControlRecord>, d0 = changed
;; Keeps: d1-d7, a1-a7
.proc HasValueBox
    movea.l [a3],a0
    move.b [ControlRecord::HILITED,a0],d0
    addq.b #1,d0 ; <INACTIVE_CONTROL>
    beq Done
    addq.b #1,d0 ; <FOUND_INACTIVE>
    beq Done
    move.w [ControlRecord::LOWEST,a0],d0
    cmp.w [ControlRecord::HIGHEST,a0],d0
    Done:
    rts
.endproc

;; Draws a scroll bar's box, if it has one, and the frame.
;; In: a3 = the control's handle
.proc DrawValueBox
    bsr.w PlaceValueBox
    bsr HasValueBox
    beq DrawFrame
    move.l [ControlRecord::DATA,a0],-[a7]
    move.l [a7],-[a7]
    movea.l [a5],a0
    pea [QuickDrawGlobals::WHITE,a0]
    Trap FillRgn
    Trap FrameRgn
    DrawFrame:
    movea.l [a3],a0
    pea [ControlRecord::RECTANGLE,a0]
    Trap FrameRect
    rts
.endproc

;; Finds which way a scroll bar goes, and how thick it is.
;; In: a0 = its rectangle
;; Out: d0 = where the coordinates along it are, a long: 0 for <Rectangle::TOP> if it stands, or 2 for
;;     <Rectangle::LEFT>, zero = set for 0, d2 = how many points it is thick, a word, d1 = changed
;; Keeps: d3-d7, a0-a7
.proc GetBarAxis
    move.w [Rectangle::BOTTOM,a0],d0
    sub.w [a0],d0
    move.w [Rectangle::RIGHT,a0],d1
    sub.w [Rectangle::LEFT,a0],d1
    cmp.w d0,d1
    bgt Lies
    move.w d1,d2
    moveq #0,d0
    rts
    Lies:
    move.w d0,d2
    moveq #Rectangle::LEFT,d0
    rts
.endproc

;; Draws an arrow.
;; In: a1 = its images for a scroll bar that lies, a3 = the control's handle, d0 = 0 if the bar stands, or 2, a word,
;;   d1 = the arrow's part, Scratch8 = where to
;; Out: d0-d2, a0-a1 = changed
.proc DrawArrow
    movea.l [a3],a0
    cmp.b [ControlRecord::HILITED,a0],d1
    bne Plain
    adda.w #ARROW_BYTES,a1
    Plain:
    tst.w d0
    bne Lies
    adda.w #4 * ARROW_BYTES,a1
    Lies:
    clr.w d0
    bsr CopyBarImage
    rts
.endproc

;; Draws an arrow's image into the port in use.
;; In: a1 = the image, two bytes a line, d0 = the <Mode>, a word, Scratch8 = the rectangle for it
;; Out: d0-d2, a0-a1 = changed
.proc CopyBarImage
    lea [IconImage].w,a0
    move.l a1,[a0]+
    move.w #2,[a0]+
    clr.l [a0]+
    move.l #ARROW_POINTS << 16 | ARROW_POINTS,[a0]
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

;; Works out where a scroll bar's box is, from its setting, and makes <ControlRecord::DATA> its region.
;; In: a3 = the control's handle, a6 = the frame of <ControlDefinitionCall>
;; Out: d0-d2, a0-a1 = changed
;; Keeps: d3-d7, a2-a7
.proc PlaceValueBox
    move.w d3,-[a7]
    lea [ControlDefinitionCall::VALUE_BOX,a6],a1
    bsr CopyBarRectangle::ToA1
    moveq #0,d1
    movea.l [a3],a0
    lea [ControlRecord::RECTANGLE,a0],a0
    bsr GetBarAxis

    ; The box can go as far as the bar is long, less the two arrows and itself.
    move.w d2,d3
    move.w [Rectangle::BOTTOM,a0,d0.w],d1
    sub.w [0,a0,d0.w],d1
    sub.w d2,d1
    sub.w d2,d1
    sub.w d2,d1
    movea.l [a3],a0
    move.w [ControlRecord::VALUE,a0],d2
    sub.w [ControlRecord::LOWEST,a0],d2
    mulu d2,d1
    move.w [ControlRecord::HIGHEST,a0],d2
    sub.w [ControlRecord::LOWEST,a0],d2
    beq AtStart
    divu d2,d1
    bsr.w RoundQuotient
    add.w d3,d1
    SetBox:
    lea [ControlDefinitionCall::VALUE_BOX,a6],a1
    add.w [0,a1,d0.w],d1
    move.w d1,[0,a1,d0.w]
    add.w d3,d1
    move.w d1,[Rectangle::BOTTOM,a1,d0.w]
    eori.w #Rectangle::LEFT,d0 ; The other way, it is a point from the edges.
    addq.w #1,[0,a1,d0.w]
    subq.w #1,[Rectangle::BOTTOM,a1,d0.w]
    move.l [ControlRecord::DATA,a0],-[a7]
    move.l a1,-[a7]
    Trap RectRgn
    move.w [a7]+,d3
    rts
    AtStart:
    move.w d3,d1
    bra SetBox
.endproc

;; Copies a control's rectangle to <Scratch8>.
;; In: a3 = the control's handle
;; Out: a0 = <ControlRecord::RECTANGLE>, a1 = <Scratch8>
;; Keeps: d0-d7, a2-a7
.proc CopyBarRectangle
    lea [Scratch8].w,a1

    ;; Copies a control's rectangle.
    ;; In: a3 = the control's handle, a1 = where to
    ;; Out: a0 = <ControlRecord::RECTANGLE>
    ;; Keeps: d0-d7, a1-a7
    ToA1:
    movea.l [a3],a0
    lea [ControlRecord::RECTANGLE,a0],a0
    move.l [a0],[a1]
    move.l [Rectangle::BOTTOM,a0],[Rectangle::BOTTOM,a1]
    Done:
    rts
.endproc

;; Finds which part of a scroll bar a point is in: <ControlMessage::HIT>. The answer is one of <ScrollBarPart>,
;; <VALUE_PART>, or <FOUND_INACTIVE>.
;; In: d3 = the point
.proc HitScrollBar
    move.b [ControlRecord::HILITED,a0],d4
    cmpi.b #FOUND_INACTIVE,d4
    beq CheckPoint
    bsr.w HasValueBox
    beq CopyBarRectangle::Done
    CheckPoint:
    lea [ControlRecord::RECTANGLE,a0],a4
    clr.w -[a7]
    move.l d3,-[a7]
    move.l a4,-[a7]
    Trap PtInRect
    tst.b [a7]+
    beq CopyBarRectangle::Done
    addq.b #2,d4 ; <FOUND_INACTIVE>
    beq Inactive

    ; The arrows.
    bsr AlignPoint
    move.w d3,d1
    sub.w [0,a4,d0.w],d1
    cmp.w d2,d1
    bgt NotStart
    moveq #ScrollBarPart::START_ARROW,d0
    bra Answer
    NotStart:
    move.w [Rectangle::BOTTOM,a4,d0.w],d1
    sub.w d3,d1
    cmp.w d2,d1
    bgt NotEnd
    moveq #ScrollBarPart::END_ARROW,d0
    Answer:
    move.w d0,[ControlDefinitionCall::ANSWER + 2,a6]
    rts
    Inactive:
    move.w #FOUND_INACTIVE,d0
    bra Answer

    ; The box, and the gray area before or after its middle.
    NotEnd:
    cmpi.w #ONLY_ARROWS,d6
    beq CopyBarRectangle::Done
    bsr.w PlaceValueBox
    bsr AlignPoint ; Back again.
    clr.w -[a7]
    move.l d3,-[a7]
    movea.l [a3],a0
    move.l [ControlRecord::DATA,a0],-[a7]
    Trap PtInRgn
    tst.b [a7]+
    beq NotBox
    move.w #VALUE_PART,d0
    bra Answer
    NotBox:
    bsr AlignPoint
    movea.l [a3],a0
    movea.l [ControlRecord::DATA,a0],a0
    movea.l [a0],a0
    lea [Region::BOX,a0],a0
    move.w [Rectangle::BOTTOM,a0,d0.w],d1
    sub.w [0,a0,d0.w],d1
    lsr.w #1,d1
    add.w [0,a0,d0.w],d1
    cmp.w d1,d3
    blt Before
    moveq #ScrollBarPart::AFTER_BOX,d0
    bra Answer
    Before:
    moveq #ScrollBarPart::BEFORE_BOX,d0
    bra Answer
.endproc

;; Gets the coordinate of a point that goes along a scroll bar into the low word, or gets it back from there.
;; In: a4 = the bar's rectangle, d3 = the point
;; Out: d0-d2 = as for <GetBarAxis>, d3 = with its words exchanged if the bar stands, a0 = the bar's rectangle
;; Keeps: d4-d7, a1-a7
.proc AlignPoint
    movea.l a4,a0
    bsr.w GetBarAxis
    bne Done
    swap d3
    Done:
    rts
.endproc

;; Makes the region of a scroll bar, or of its box: <ControlMessage::REGION>. For the box it also makes the gray area's
;; pattern the one for dragging it.
;; In: d3 = the region, with bit 31 set for the box
.proc MakeBarRegion
    tst.l d3
    bmi BoxRegion
    move.l d3,-[a7]
    pea [ControlRecord::RECTANGLE,a0]
    Trap RectRgn
    rts
    BoxRegion:
    bsr.w PlaceValueBox
    movea.l [a3],a0
    move.l [ControlRecord::DATA,a0],-[a7]
    move.l d3,-[a7]
    clr.b [a7]
    Trap CopyRgn
    bsr GetBarPattern
    move.l [a0]+,[DragPattern].w
    move.l [a0],[DragPattern + 4].w
    rts
.endproc

;; Gets the gray area's pattern.
;; Out: a0 = its address, d0-d2, a1 = changed
.proc GetBarPattern
    subq.w #4,a7
    move.w #SCROLL_BAR_PATTERN,-[a7]
    Trap GetPattern
    movea.l [a7]+,a0
    movea.l [a0],a0
    rts
.endproc

;; Sets a scroll bar by where its box was dragged: <ControlMessage::POSITION>.
;; In: d3 = how far down it was dragged, the high word, and how far to the right
.proc SetBarValue
    movea.l [ControlRecord::DATA,a0],a0
    movea.l [a0],a0
    lea [Region::BOX,a0],a4
    add.w [Rectangle::LEFT,a4],d3
    swap d3
    add.w [a4],d3
    movea.l [a3],a0
    lea [ControlRecord::RECTANGLE,a0],a0
    bsr.w GetBarAxis
    beq Aligned
    swap d3

    ; The way from the start, times the settings, divided by the whole way.
    Aligned:
    sub.w [0,a0,d0.w],d3
    sub.w d2,d3
    move.w [Rectangle::BOTTOM,a0,d0.w],d1
    sub.w [0,a0,d0.w],d1
    sub.w d2,d1
    sub.w d2,d1
    sub.w d2,d1
    move.w d1,d2
    movea.l [a3],a0
    move.w [ControlRecord::HIGHEST,a0],d1
    sub.w [ControlRecord::LOWEST,a0],d1
    mulu d3,d1
    divu d2,d1
    bsr RoundQuotient
    add.w [ControlRecord::LOWEST,a0],d1
    move.l a3,-[a7]
    move.w d1,-[a7]
    Trap SetCtlValue
    rts
.endproc

;; Makes the region for a new scroll bar's box: <ControlMessage::MAKE>.
.proc MakeScrollBar
    subq.w #4,a7
    Trap NewRgn
    movea.l [a3],a0
    move.l [a7]+,[ControlRecord::DATA,a0]
    rts
.endproc

;; Gives that region back: <ControlMessage::DISPOSE>.
.proc ForgetScrollBar
    movea.l [ControlRecord::DATA,a0],a0
    Trap DisposHandle
    rts
.endproc

;; Rounds a quotient of a DIVU up if the remainder is more than half of the divisor.
;; In: d1 = the remainder, the high word, and the quotient, d2 = the divisor, a word
;; Out: d1 = the quotient, a word, and changed above it
;; Keeps: d0, d2-d7, a0-a7
.proc RoundQuotient
    move.w d0,-[a7]
    move.w d2,d0
    lsr.w #1,d0
    swap d1
    cmp.w d0,d1
    ble Down
    swap d1
    addq.w #1,d1
    Done:
    move.w [a7]+,d0
    rts
    Down:
    swap d1
    bra Done
.endproc

;; Says how a scroll bar's box may be dragged: <ControlMessage::LIMITS>.
;; In: d3 = the address of a <PartDrag>, which has the mouse's point first
.proc GetDragLimits
    movea.l d3,a4
    move.l [a4],d3
    lea [a4],a2
    movea.l a2,a1
    bsr.w CopyBarRectangle::ToA1
    movea.l a2,a0
    bsr.w GetBarAxis
    move.w d2,-[a7]

    ; D2 leaves out the arrows, and adds some room at the sides.
    swap d2
    move.w #-DRAG_LIMIT_POINTS & $FFFF,d2
    move.w d0,d4
    beq Stands
    swap d2
    bra InsetKnown
    Stands:
    swap d3
    InsetKnown:
    move.l a2,-[a7]
    move.l d2,-[a7]
    Trap InsetRect
    lea [PartDrag::SLOP,a4],a0
    move.l [a4],[a0]
    move.l [Rectangle::BOTTOM,a4],[Rectangle::BOTTOM,a0]
    move.l #(-DRAG_SLOP_POINTS & $FFFF) << 16,d0
    tst.w d4
    beq SlopKnown
    swap d0
    SlopKnown:
    move.l a0,-[a7]
    move.l d0,-[a7]
    Trap InsetRect

    ; The mouse stays as far from the box's start and end as it is now.
    movea.l [a3],a0
    movea.l [ControlRecord::DATA,a0],a0
    movea.l [a0],a0
    sub.w [Region::BOX,a0,d4.w],d3
    add.w d3,[0,a2,d4.w]
    move.w [a7]+,d2
    subq.w #1,d2
    sub.w d2,[Rectangle::BOTTOM,a2,d4.w]
    add.w d3,[Rectangle::BOTTOM,a2,d4.w]

    ; <DragAxis::DOWN>, or <DragAxis::ACROSS>.
    lsr.w #1,d4
    eori.w #1,d4
    addq.w #1,d4
    move.w d4,[PartDrag::AXIS,a4]
    rts
.endproc
