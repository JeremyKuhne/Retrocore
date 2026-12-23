; retrocore: style=strict
;; Macintosh SE ROM: the buttons' definition procedure ($437A28-$437D51)
;;
;; The resource 'CDEF' 0, version 4, for buttons, check boxes and radio buttons. The Control Manager calls it with a
;; <ControlMessage>. A title may have several lines, with <RETURN_CHARACTER> between them.
;;
;; The Macintosh Plus has this in its System file. *Inside Macintosh*, Volume III (INSIDEMAC3), describes the controls.

;; The stack of <ButtonDefinition> and <ScrollBarDefinition>, as offsets from A6.
.enum ControlDefinitionCall
    LOCALS = -30
    ;; The rectangle of a scroll bar's box.
    VALUE_BOX = -30
    ;; The port's pen, a copy.
    PEN = -20
    ;; The message's parameter: a part's number, a point or an address.
    PARAMETER = 8
    ;; One of <ControlMessage>: a word.
    MESSAGE = 12
    ;; The control's handle.
    CONTROL = 14
    ;; The control's variation: a word. For a button it is one of <ButtonShape>, with <WINDOW_FONT>.
    VARIATION = 18
    ;; The answer, for <ControlMessage::HIT> a part's number: a long.
    ANSWER = 20
.endenum

;; How many bytes the parameters have.
CONTROL_DEFINITION_PARAMETERS = 12

;; What kind of button it is.
.enum ButtonShape
    ;; A button with round corners.
    ;; Also: pushButProc (INSIDEMAC3)
    BUTTON = 0
    ;; A check box, which has a cross while <ControlRecord::VALUE> is odd.
    ;; Also: checkBoxProc (INSIDEMAC3)
    CHECK_BOX = 1
    ;; A round one, which has a dot while <ControlRecord::VALUE> is odd.
    ;; Also: radioButProc (INSIDEMAC3)
    RADIO_BUTTON = 2
.endenum

;; Of a button's variation, the bits with its <ButtonShape>.
BUTTON_SHAPES = 7

;; Added to <ButtonShape> for a title in the window's font, and not the system's.
;; Also: useWFont (INSIDEMAC3)
WINDOW_FONT = 8

;; What <ControlRecord::HILITED> has, besides <INACTIVE_CONTROL>, for a control that can't be used. The mouse finds this
;; one: the definition procedure answers with this number.
FOUND_INACTIVE = 254

;; The size of the system font's text if <ROM85> says that this is a 64 KB ROM. Otherwise it is <SysFontSize>, or, if
;; that is 0, <DefaultFontSize>.
SYSTEM_TEXT_POINTS = 12

;; A check box's height and width, how far it is from the control's left, and how far the title is.
CHECK_BOX_POINTS = 12
CHECK_BOX_LEFT = 2
CHECK_BOX_TITLE_LEFT = 18

    RomBlock 11, ButtonDefinition, ScrollBarDefinition

;; Draws a button, finds whether a point is in it, or makes its region. The other messages of <ControlMessage> do
;; nothing.
;; In: 4(a7) = the message's parameter, 8(a7) = one of <ControlMessage>, a word, 10(a7) = the control's handle, 14(a7) =
;;   its variation, a word
;; Out: a7 = without the parameters, (a7) = the answer, a long that the caller has made room for, which the messages
;;   from <ControlMessage::MAKE> on leave as it is
;; Keeps: d3-d7, a2-a6
.proc ButtonDefinition
    bra Start
    .dbyt 0
    .byte "CDEF"
    .dbyt 0, 4 ; its number and version
    Start:
    link a6,#ControlDefinitionCall::LOCALS
    movem.l d3-d7/a1-a4,-[a7]
    cmpi.w #ControlMessage::MAKE,[ControlDefinitionCall::MESSAGE,a6]
    bge.w Done
    pea [ControlDefinitionCall::PEN,a6]
    Trap GetPenState
    Trap PenNormal
    lea [ControlDefinitionCall::PARAMETER,a6],a0
    move.l [a0]+,d3
    move.w [a0]+,d0
    movea.l [a0]+,a3
    move.w [a0]+,d6
    move.w d6,d7
    andi.w #BUTTON_SHAPES,d6
    clr.l [a0]
    movea.l [a3],a0
    add.w d0,d0
    lea [ButtonRoutines,pc],a1
    adda.w [0,a1,d0.w],a1
    jsr [a1]
    pea [ControlDefinitionCall::PEN,a6]
    Trap SetPenState
    Done:
    movem.l [a7]+,d3-d7/a1-a4
    unlk a6
    movea.l [a7]+,a0
    adda.w #CONTROL_DEFINITION_PARAMETERS,a7
    jmp [a0]
.endproc

;; The routines for the first three of <ControlMessage>, as offsets from here. Each gets the parameter in D3, the
;; <ButtonShape> in D6, the whole variation in D7, the control's handle in A3, and its record in A0. A6 is the frame of
;; <ControlDefinitionCall>.
ButtonRoutines:
    .dbyt DrawButton - ButtonRoutines, HitButton - ButtonRoutines, MakeButtonRegion - ButtonRoutines

;; The end of <DrawButton> for a hidden control.
.proc LeaveButton
    rts
.endproc

;; Draws a button: <ControlMessage::DRAW>. For a check box's part, its title is drawn over the old one without erasing
;; it first.
.proc DrawButton
    tst.b [ControlRecord::VISIBLE,a0]
    beq LeaveButton
    bsr.w GetCornerSize
    lea [ControlRecord::RECTANGLE,a0],a4
    tst.b d6
    beq Erase
    tst.b d3
    bne Erased
    Erase:
    move.l a4,-[a7]
    move.l d4,-[a7]
    Trap EraseRoundRect

    ; The title is in the system's font, or the window's.
    Erased:
    movea.l [a5],a0
    movea.l [a0],a0
    move.l [DrawingPort::FONT,a0],-[a7] ; And the style.
    move.w [DrawingPort::TEXT_SIZE,a0],-[a7]
    subq.w #WINDOW_FONT,d7
    bge FontSet
    clr.l [DrawingPort::FONT,a0]
    move.w #SYSTEM_TEXT_POINTS,d0
    tst.w [ROM85].w
    bmi SizeKnown
    move.w [SysFontSize].w,d0
    bne SizeKnown
    move.b [DefaultFontSize].w,d0
    SizeKnown:
    move.w d0,[DrawingPort::TEXT_SIZE,a0]

    ; Only the control's rectangle is drawn in. A2 has the old clipping region until the end.
    FontSet:
    move.l [DrawingPort::CLIP,a0],-[a7]
    clr.l -[a7]
    Trap NewRgn
    movea.l [a7],a2
    Trap GetClip
    movea.l [a3],a0
    pea [ControlRecord::RECTANGLE,a0]
    Trap ClipRect
    move.l a2,-[a7]
    move.l [4,a7],-[a7]
    Trap SectRgn

    ; How many lines the title has.
    movem.l d4/a2-a3,-[a7]
    movea.l [a3],a0
    lea [ControlRecord::TITLE,a0],a2
    lea [ControlRecord::RECTANGLE,a0],a4
    moveq #0,d7
    move.b [a2],d7
    beq.w TitleDrawn
    moveq #0,d4
    CountLine:
    addq.w #1,d4
    bsr.w FindTitleLine
    tst.b d7
    bpl CountLine

    ; D5 is the last line's base: all of them are in the rectangle's middle.
    move.b [a2],d7
    subq.w #8,a7
    movea.l a7,a3
    move.l a3,-[a7]
    Trap GetFontInfo
    bsr.w GetLineHeight
    mulu d4,d0
    move.w [Rectangle::BOTTOM,a4],d1
    move.w d1,d5
    sub.w [a4],d1
    sub.w d0,d1
    asr.w #1,d1
    sub.w d1,d5
    sub.w [FontInfo::LEADING,a3],d5
    sub.w [FontInfo::DESCENT,a3],d5

    ; The lines, from the last one up.
    DrawLine:
    bsr.w FindTitleLine
    clr.w -[a7]
    move.l a2,-[a7]
    move.w d7,d0
    addq.b #2,d0
    move.w d0,-[a7]
    move.w d3,-[a7]
    Trap TextWidth
    move.w [a7]+,d0
    tst.b d6
    beq Centered
    move.w [Rectangle::LEFT,a4],d1
    addi.w #CHECK_BOX_TITLE_LEFT,d1
    bra LeftKnown
    Centered:
    move.w [Rectangle::RIGHT,a4],d1
    sub.w [Rectangle::LEFT,a4],d1
    sub.w d0,d1
    asr.w #1,d1
    add.w [Rectangle::LEFT,a4],d1
    LeftKnown:
    move.w d1,-[a7]
    move.w d5,-[a7]
    Trap MoveTo
    move.l a2,-[a7]
    move.w d7,d0
    addq.b #2,d0
    move.w d0,-[a7]
    move.w d3,-[a7]
    Trap DrawText
    bsr GetLineHeight
    sub.w d0,d5
    tst.b d7
    bpl DrawLine
    addq.w #8,a7
    TitleDrawn:
    movem.l [a7]+,d4/a2-a3
    movea.l [a5],a0
    movea.l [a0],a0
    move.w [a7]+,[DrawingPort::TEXT_SIZE,a0]
    move.l [a7]+,[DrawingPort::FONT,a0]
    tst.b d6
    bne.w DrawCheckBox
    move.l a4,-[a7]
    move.l d4,-[a7]
    Trap FrameRoundRect
    movea.l [a3],a0
    move.b [ControlRecord::HILITED,a0],d0
    beq PutClipBack
    cmpi.b #FOUND_INACTIVE,d0
    bcc DrawInactiveButton
    move.l a4,-[a7]
    move.l d4,-[a7]
    Trap InverRoundRect

    ;; The end of drawing.
    ;; In: a2 = the old clipping region, a copy
    PutClipBack:
    Trap PenNormal
    move.l a2,-[a7]
    Trap SetClip
    move.l a2,-[a7]
    Trap DisposRgn
    rts
.endproc

;; Finds the start of a title's line from its end.
;; In: a2 = the title, a string, d7 = the line's last character, or 0 for an empty first line, a word
;; Out: d3 = how many characters the line has, a long, d7 = the last character of the line above it, as the low byte, or
;;     $FF if this is the first
;; Keeps: d0-d2, d4-d6, a0-a7
.proc FindTitleLine
    moveq #0,d3
    tst.b d7
    beq Found
    NextCharacter:
    cmpi.b #RETURN_CHARACTER,[0,a2,d7.w]
    beq Found
    addq.w #1,d3
    subq.b #1,d7
    bne NextCharacter
    Found:
    subq.b #1,d7
    rts
.endproc

;; Gets a line's height.
;; In: a3 = the font's <FontInfo>
;; Out: d0 = the height, a long
;; Keeps: d1-d7, a0-a7
.proc GetLineHeight
    moveq #0,d0
    add.w [a3],d0
    add.w [FontInfo::DESCENT,a3],d0
    add.w [FontInfo::LEADING,a3],d0
    rts
.endproc

;; The end of <DrawButton> for a button that can't be used: makes it gray.
.proc DrawInactiveButton
    bsr PaintControlGray
    bra DrawButton::PutClipBack
.endproc

;; Makes the inside of a control gray: every second point white.
;; In: a4 = the control's rectangle
;; Out: d0-d2, a0-a1 = changed
.proc PaintControlGray
    move.l a4,-[a7]
    move.l #1 << 16 | 3,-[a7]
    Trap InsetRect
    move.l a4,-[a7]
    movea.l [a5],a0
    pea [QuickDrawGlobals::GRAY,a0]
    Trap PenPat
    move.w #GRAY_MODE,-[a7]
    Trap PenMode
    Trap PaintRect
    Trap PenNormal
    move.l a4,-[a7]
    move.l #(-1 & $FFFF) << 16 | (-3 & $FFFF),-[a7]
    Trap InsetRect
    rts
.endproc

;; Finds how round a control's corners are.
;; In: a0 = the <ControlRecord>, d6 = the <ButtonShape>
;; Out: d4 = the corners' height and width, half the button's height, or 0 for the others, d0 = changed
;; Keeps: d1-d3, d5-d7, a0-a7
.proc GetCornerSize
    tst.b d6
    bne NotRound
    move.w [ControlRecord::RECTANGLE + Rectangle::BOTTOM,a0],d4
    sub.w [ControlRecord::RECTANGLE + Rectangle::TOP,a0],d4
    lsr.w #1,d4
    move.w d4,d0
    swap d4
    move.w d0,d4
    rts
    NotRound:
    moveq #0,d4
    rts
.endproc

;; Checks whether a point is in a button: <ControlMessage::HIT>. The answer is <BUTTON_PART> or one more, for the
;; others, or <FOUND_INACTIVE>.
.proc HitButton
    move.b [ControlRecord::HILITED,a0],d4
    addq.b #1,d4 ; <INACTIVE_CONTROL>
    beq Done
    clr.w -[a7]
    move.l d3,-[a7]
    pea [ControlRecord::RECTANGLE,a0]
    Trap PtInRect
    tst.b [a7]+
    beq Done
    addq.b #1,d4
    beq Inactive
    move.w #BUTTON_PART,[ControlDefinitionCall::ANSWER + 2,a6]
    tst.b d6
    beq Done
    addq.w #1,[ControlDefinitionCall::ANSWER + 2,a6]
    Done:
    rts
    Inactive:
    move.w #FOUND_INACTIVE,[ControlDefinitionCall::ANSWER + 2,a6]
    rts
.endproc

;; Makes a button's region, and makes gray the pattern for dragging it: <ControlMessage::REGION>.
;; In: d3 = the region
.proc MakeButtonRegion
    tst.b d6
    bne NotRound
    bsr GetCornerSize
    Trap HidePen
    Trap OpenRgn
    bset #LOCKED_BIT,[a3]
    movea.l [a3],a0
    pea [ControlRecord::RECTANGLE,a0]
    move.l d4,-[a7]
    Trap FrameRoundRect
    move.l d3,-[a7]
    Trap CloseRgn
    Trap ShowPen
    bclr #LOCKED_BIT,[a3]
    SetPattern:
    movea.l [a5],a0
    lea [QuickDrawGlobals::GRAY,a0],a0
    move.l [a0]+,[DragPattern].w
    move.l [a0],[DragPattern + 4].w
    rts
    NotRound:
    move.l d3,-[a7]
    pea [ControlRecord::RECTANGLE,a0]
    Trap RectRgn
    bra SetPattern
.endproc

;; Draws a check box or a radio button before its title, and ends <DrawButton>.
;; In: a4 = the control's rectangle, d6 = the <ButtonShape>, a3 = the control's handle, a2 = the old clipping region
.proc DrawCheckBox
    subq.w #8,a7

    ; Its rectangle, (a7), is in the middle of the control's height.
    move.w [Rectangle::BOTTOM,a4],d0
    move.w d0,d1
    sub.w [a4],d0
    subi.w #CHECK_BOX_POINTS,d0
    asr.w #1,d0
    sub.w d0,d1
    move.w d1,[Rectangle::BOTTOM,a7]
    subi.w #CHECK_BOX_POINTS,d1
    move.w d1,[a7]
    move.w [Rectangle::LEFT,a4],d1
    addq.w #CHECK_BOX_LEFT,d1
    move.w d1,[Rectangle::LEFT,a7]
    addi.w #CHECK_BOX_POINTS,d1
    move.w d1,[Rectangle::RIGHT,a7]
    move.l a7,-[a7]
    Trap EraseRect
    movea.l [a3],a0
    move.w [ControlRecord::VALUE,a0],d5
    move.b [ControlRecord::HILITED,a0],d0
    beq PenSet
    cmpi.b #FOUND_INACTIVE,d0
    bcs Pressed
    bsr.w PaintControlGray
    bra PenSet

    ; While it is pressed its frame is thicker.
    Pressed:
    move.l #2 << 16 | 2,-[a7]
    Trap PenSize
    PenSet:
    move.l a7,-[a7]
    cmpi.b #ButtonShape::RADIO_BUTTON,d6
    beq Round
    Trap FrameRect
    bra FrameDrawn
    Round:
    Trap FrameOval
    FrameDrawn:
    Trap PenNormal
    lsr.w #1,d5
    bcc Done
    cmpi.w #ButtonShape::RADIO_BUTTON,d6
    beq Dot

    ; The cross: from the top left to the bottom right, and from the top right to the bottom left.
    move.l a7,-[a7]
    move.l [OneOne].w,-[a7]
    Trap InsetRect
    move.l [a7],-[a7]
    Trap MoveTo
    move.l [Rectangle::BOTTOM,a7],-[a7]
    Trap LineTo
    move.w [Rectangle::RIGHT,a7],-[a7]
    move.w [2,a7],-[a7]
    subq.w #1,[a7]
    Trap MoveTo
    move.w [Rectangle::LEFT,a7],-[a7]
    subq.w #1,[a7]
    move.w [6,a7],-[a7]
    Trap LineTo
    bra Done
    Dot:
    move.l a7,-[a7]
    move.l #3 << 16 | 3,-[a7]
    Trap InsetRect
    move.l a7,-[a7]
    Trap PaintOval
    Done:
    addq.w #8,a7
    bra.w DrawButton::PutClipBack
.endproc
