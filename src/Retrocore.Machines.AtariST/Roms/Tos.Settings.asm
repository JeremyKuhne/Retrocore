; retrocore: style=strict
;; TOS: THE VDI'S SETTINGS
;;
;; The VDI's functions by their numbers, and those that open the screen for a program, set how it draws, answer what is
;; set, and ask the keyboard and the mouse. A function finds its arguments through <CallControl>, <IntegerInput> and
;; <PointInput>, writes its answers through <IntegerOutput> and <PointOutput>, and has the program's settings at
;; <CurrentWorkstation>. A setting that isn't allowed is replaced by one that is, and the function answers with what it
;; has set. The names in the descriptions are those of Digital Research's C library. Tos.asm describes the system as a
;; whole.

;; Runs a VDI call: finds the workstation, copies its settings to the line-A variables, and calls the function. A handle
;; or a function that doesn't exist does nothing, but for the numbers of answers, which are 0.
.proc RunVdi
    ; D6: the handle. D7: the function.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [CallControl],a5
    move.w [ControlArray::HANDLE,a5],d6
    move.w [a5],d7
    clr.w [ControlArray::OUTPUT_POINTS,a5]
    clr.w [ControlArray::OUTPUT_WORDS,a5]
    clr.w [AnswersSizes]

    ; The functions that open a workstation have no handle yet.
    cmp.w #1,d7
    beq.w TestLow
    cmp.w #100,d7
    beq.w TestLow
    movea.l #FirstWorkstation,a4

    ; The workstation with the handle.
    NextWorkstation:
    cmp.w [Workstation::HANDLE,a4],d6
    beq CopySettings
    movea.l [Workstation::NEXT,a4],a4
    move.l a4,d0
    bne NextWorkstation
    bra.w Return
    CopySettings:
    move.l a4,[CurrentWorkstation]
    move.w [Workstation::CLIPS,a4],d0
    move.w d0,[Clips]
    move.w d0,[DeviceClips]
    move.w [Workstation::CLIP_LEFT,a4],[ClipLeft]
    move.w [Workstation::CLIP_TOP,a4],[ClipTop]
    move.w [Workstation::CLIP_RIGHT,a4],[ClipRight]
    move.w [Workstation::CLIP_BOTTOM,a4],[ClipBottom]
    move.w [Workstation::WRITE_MODE,a4],[WriteMode]
    move.l [Workstation::PATTERN,a4],[PatternPlace]
    move.w [Workstation::PATTERN_MASK,a4],[PatternMask]
    cmpi.w #FillKind::OWN,[Workstation::FILL_KIND,a4]
    bne NoPlanes
    move.w [Workstation::PATTERN_PLANES,a4],[PatternPlanes]
    bra CopyText
    NoPlanes:
    clr.w [PatternPlanes]
    CopyText:
    move.l [Workstation::LOADED_FONTS,a4],[LoadedFonts]
    move.w [Workstation::FONT_COUNT,a4],[DeviceFaces]
    move.w [Workstation::SCALE_STEP,a4],[ScaleStep]
    move.w [Workstation::SCALES_UP,a4],[ScalesUp]
    move.w [Workstation::SCALES_TEXT,a4],[Scales]
    move.l [Workstation::FONT,a4],[CurrentFont]
    movea.l [CurrentFont],a0
    .if TOS_VERSION < $104
    clr.w d0
    .endif
    move.w [FontHeader::FLAGS,a0],d0
    and.w #1 << FontFlag::IS_MONOSPACED,d0
    move.w d0,[IsMonospaced]
    move.w [Workstation::EFFECT_BUFFER_2,a4],[EffectBuffer2]
    move.l [Workstation::EFFECT_BUFFER,a4],[EffectBuffer]
    move.w [Workstation::TEXT_EFFECTS,a4],[TextEffects]
    move.w [Workstation::TEXT_ALIGN_X,a4],[TextAlignX]
    move.w [Workstation::TEXT_ALIGN_Y,a4],[TextAlignY]
    move.w [a4],[TextAngle]

    ; The functions 1 to 39, and those from 100 to 131.
    TestLow:
    cmp.w #1,d7
    blt TestHigh
    cmp.w #39,d7
    bgt TestHigh
    subq.w #1,d7
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #LowVdiCalls,a1
    movea.l [0,a0,a1.l],a0
    jsr [a0]
    bra Return
    TestHigh:
    cmp.w #100,d7
    blt Return
    cmp.w #131,d7
    bgt Return
    sub.w #100,d7
    movea.w d7,a0
    adda.l a0,a0
    adda.l a0,a0
    movea.l #HighVdiCalls,a1
    movea.l [0,a0,a1.l],a0
    jsr [a0]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; The sine of an angle, times <WHOLE>, from a table for each degree from 0 to 90. Between two degrees it is as far
;; between their sines.
;; In: a7 = the stack, with the return address and the angle in tenths of a degree, from 0 on, a word
;; Out: d0 = the sine
.proc GetSine
    .enum Frame
        LOCALS = -$E
        QUARTER = -$A
        SINE = -8
        TENTHS = -6
        DEGREES = -4
        UNUSED = -2
        ANGLE = 8
    .endenum
    link a6,#Frame::LOCALS
    bra TestTurn
    LessTurn:
    subi.w #ANGLE_360,[Frame::ANGLE,a6]
    TestTurn:
    cmpi.w #ANGLE_360,[Frame::ANGLE,a6]
    bgt LessTurn
    move.w [Frame::ANGLE,a6],d0
    ext.l d0
    divs #ANGLE_90,d0
    move.w d0,[Frame::QUARTER,a6]
    move.w #1,[Frame::UNUSED,a6]
    move.w [Frame::QUARTER,a6],d0
    bra GoToQuarter
    FirstQuarter:
    bra LookUp
    SecondQuarter:
    move.w #ANGLE_180,d0
    sub.w [Frame::ANGLE,a6],d0
    move.w d0,[Frame::ANGLE,a6]
    bra LookUp
    ThirdQuarter:
    subi.w #ANGLE_180,[Frame::ANGLE,a6]
    bra LookUp
    FourthQuarter:
    move.w #ANGLE_360,d0
    sub.w [Frame::ANGLE,a6],d0
    move.w d0,[Frame::ANGLE,a6]
    bra LookUp
    FullTurn:
    subi.w #ANGLE_360,[Frame::ANGLE,a6]
    bra LookUp
    .if TOS_VERSION < $104
    bra LookUp
    .endif
    GoToQuarter:
    cmp.w #4,d0
    bhi LookUp
    asl.w #2,d0
    movea.w d0,a0
    adda.l #AngleParts,a0
    movea.l [a0],a0
    jmp [a0]
    LookUp:
    move.w [Frame::ANGLE,a6],d0
    ext.l d0
    divs #10,d0
    move.w d0,[Frame::DEGREES,a6]
    move.w [Frame::ANGLE,a6],d0
    ext.l d0
    divs #10,d0
    swap d0
    move.w d0,[Frame::TENTHS,a6]
    movea.w [Frame::DEGREES,a6],a0
    adda.l a0,a0
    adda.l #SineTable,a0
    move.w [a0],[Frame::SINE,a6]
    tst.w [Frame::TENTHS,a6]
    beq TestSign
    movea.w [Frame::DEGREES,a6],a0
    addq.w #1,a0
    adda.l a0,a0
    movea.l #SineTable,a1
    move.w [0,a0,a1.l],d0
    sub.w [Frame::SINE,a6],d0
    muls [Frame::TENTHS,a6],d0
    ext.l d0
    divs #10,d0
    add.w d0,[Frame::SINE,a6]

    ; The second half of the circle has the first one's sines below 0.
    TestSign:
    cmpi.w #1,[Frame::QUARTER,a6]
    ble Return
    move.w [Frame::SINE,a6],d0
    neg.w d0
    move.w d0,[Frame::SINE,a6]
    Return:
    move.w [Frame::SINE,a6],d0
    unlk a6
    rts
.endproc

;; The cosine of an angle, times <WHOLE>: the sine of the angle and 90 degrees.
;; In: a7 = the stack, with the return address and the angle in tenths of a degree, from 0 to <ANGLE_360>, a word
;; Out: d0 = the cosine
.proc GetCosine
    .enum Frame
        ANGLE = 8
    .endenum
    link a6,#-4
    move.w [Frame::ANGLE,a6],d0
    add.w #ANGLE_90,d0
    move.w d0,[Frame::ANGLE,a6]
    cmpi.w #ANGLE_360,[Frame::ANGLE,a6]
    ble DoGetSine
    subi.w #ANGLE_360,[Frame::ANGLE,a6]
    DoGetSine:
    move.w [Frame::ANGLE,a6],[a7]
    bsr.w GetSine
    unlk a6
    rts
.endproc

;; The VDI's function 15, `vsl_type`: sets the pattern of lines, 1 to 6 for one of the VDI's and 7 for the program's
;; own.
.proc SetLineStyle
    ; D7: the style.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    subq.w #1,d7
    cmp.w #7,d7
    bge SetStyle
    tst.w d7
    bge SetLineStyle
    SetStyle:
    clr.w d7
    SetLineStyle:
    movea.l [CurrentWorkstation],a0
    move.w d7,d0
    move.w d0,[Workstation::LINE_STYLE,a0]
    addq.w #1,d0
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The VDI's function 16, `vsl_width`: sets how wide lines are, which is an odd number of pixels up to <ThickestLine>.
.proc SetLineWidth
    ; D7: the width.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [PointInput],a0
    move.w [a0],d7
    cmp.w #1,d7
    bge TestThickestLine
    moveq #1,d7
    bra StepWidth
    TestThickestLine:
    cmp.w [ThickestLine],d7
    ble StepWidth
    move.w [ThickestLine],d7
    StepWidth:
    subq.w #1,d7
    ext.l d7
    divs #2,d7
    asl.w #1,d7
    addq.w #1,d7
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_POINTS,a0]
    movea.l [PointOutput],a5
    movea.l [CurrentWorkstation],a0
    move.w d7,d0
    move.w d0,[Workstation::LINE_WIDTH,a0]
    move.w d0,[a5]+
    clr.w [a5]
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The VDI's function 108, `vsl_ends`: sets how lines start and end, <LineEnd>.
.proc SetLineEnds
    ; D6: the end. D7: the start.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [CallControl],a0
    move.w #2,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a5
    move.w [a5]+,d7
    tst.w d7
    blt SetStart
    cmp.w #2,d7
    ble SetEnd
    SetStart:
    clr.w d7
    SetEnd:
    move.w [a5],d6
    tst.w d6
    blt SetEnd2
    cmp.w #2,d6
    ble SetLineStart
    SetEnd2:
    clr.w d6
    SetLineStart:
    movea.l [IntegerOutput],a5
    movea.l [CurrentWorkstation],a4
    move.w d7,d0
    move.w d0,[Workstation::LINE_START,a4]
    move.w d0,[a5]+
    move.w d6,d0
    move.w d0,[Workstation::LINE_END,a4]
    move.w d0,[a5]
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 17, `vsl_color`: sets the color of lines.
.proc SetLineColor
    ; D7: the color.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    cmp.w [DeviceColors],d7
    bge SetColor
    tst.w d7
    bge SetLineColor
    SetColor:
    moveq #1,d7
    SetLineColor:
    movea.l [IntegerOutput],a0
    move.w d7,[a0]
    movea.l [CurrentWorkstation],a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorNumbers,a1
    move.w [a1],[Workstation::LINE_COLOR,a0]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The VDI's function 19, `vsm_height`: sets how high markers are, which is a multiple of the smallest one's height. It
;; keeps the height that was asked for, within the limits, and answers with the size that markers get.
.proc SetMarkerHeight
    ; D7: the height.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [PointInput],a0
    move.w [2,a0],d7
    cmp.w [LowestMarker],d7
    bge TestHighestMarker
    move.w [LowestMarker],d7
    bra SetMarkerHeight
    TestHighestMarker:
    cmp.w [HighestMarker],d7
    ble SetMarkerHeight
    move.w [HighestMarker],d7
    SetMarkerHeight:
    movea.l [CurrentWorkstation],a4
    move.w d7,[Workstation::MARKER_HEIGHT,a4]
    move.w [LowestMarker],d0
    ext.l d0
    divs #2,d0
    add.w d0,d7
    ext.l d7
    divs [LowestMarker],d7
    move.w d7,[Workstation::MARKER_SCALE,a4]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_POINTS,a0]
    movea.l [PointOutput],a5
    move.w d7,d0
    muls [NarrowestMarker],d0
    move.w d0,[a5]+
    move.w d7,d0
    muls [LowestMarker],d0
    move.w d0,[a5]
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 18, `vsm_type`: sets the marker, 1 to 6: a point, a plus sign, a star, a square, a cross or a
;; diamond. Others get the star.
.proc SetMarkerKind
    ; D7: the kind.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    subq.w #1,d7
    cmp.w #6,d7
    bge Skip
    tst.w d7
    bge SetKind
    Skip:
    moveq #2,d0
    bra SetKind2
    SetKind:
    move.w d7,d0
    SetKind2:
    move.w d0,d7
    movea.l [CurrentWorkstation],a0
    move.w d7,d0
    move.w d0,[Workstation::MARKER_KIND,a0]
    addq.w #1,d0
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The VDI's function 20, `vsm_color`: sets the color of markers.
.proc SetMarkerColor
    ; D7: the color.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    cmp.w [DeviceColors],d7
    bge Skip
    tst.w d7
    bge SetColor
    Skip:
    moveq #1,d0
    bra SetColor2
    SetColor:
    move.w d7,d0
    SetColor2:
    move.w d0,d7
    movea.l [IntegerOutput],a0
    move.w d7,[a0]
    movea.l [CurrentWorkstation],a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorNumbers,a1
    move.w [a1],[Workstation::MARKER_COLOR,a0]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The VDI's function 23, `vsf_interior`: sets what to fill with, <FillKind>.
.proc SetFillKind
    ; D7: the kind.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    cmp.w #4,d7
    bgt SetKind
    tst.w d7
    bge SetFillKind
    SetKind:
    clr.w d7
    SetFillKind:
    movea.l [CurrentWorkstation],a0
    move.w d7,d0
    move.w d0,[Workstation::FILL_KIND,a0]
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    jsr [ChoosePattern]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The VDI's function 24, `vsf_style`: sets the number of the pattern, 1 to 24, or of the hatching, 1 to 12.
.proc SetFillPattern
    ; D7: the number.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    movea.l [CurrentWorkstation],a5
    cmpi.w #FillKind::PATTERN,[Workstation::FILL_KIND,a5]
    bne TestNumber
    cmp.w #24,d7
    bgt SetNumber
    cmp.w #1,d7
    bge Skip
    SetNumber:
    moveq #1,d7
    Skip:
    bra SetFillIndex
    TestNumber:
    cmp.w #12,d7
    bgt SetNumber2
    cmp.w #1,d7
    bge SetFillIndex
    SetNumber2:
    moveq #1,d7
    SetFillIndex:
    movea.l [IntegerOutput],a0
    move.w d7,d0
    move.w d0,[a0]
    subq.w #1,d0
    move.w d0,[Workstation::FILL_INDEX,a5]
    jsr [ChoosePattern]
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The VDI's function 25, `vsf_color`: sets the color to fill with.
.proc SetFillColor
    ; D7: the color.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    cmp.w [DeviceColors],d7
    bge SetColor
    tst.w d7
    bge SetFillColor
    SetColor:
    moveq #1,d7
    SetFillColor:
    movea.l [IntegerOutput],a0
    move.w d7,[a0]
    movea.l [CurrentWorkstation],a0
    movea.w d7,a1
    adda.l a1,a1
    adda.l #ColorNumbers,a1
    move.w [a1],[Workstation::FILL_COLOR,a0]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The VDI's function 28, `vrq_locator` and `vsm_locator`: puts the pointer at a place, and asks for its place. When
;; asked to wait, it shows the pointer and waits for a button's change or a key. Otherwise it answers with whatever is
;; there: the number of points answered says whether the mouse has moved, and that of words whether a button has changed
;; or a key was pressed.
.proc GetLocator
    .if TOS_VERSION < $104
    .enum Frame
        LOCALS = -2
        ANSWER = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    .else
    ; D6: whether it has pressed. D7: whether it has moved.
    link a6,#0
    movem.l d3-d7/a5,-[a7]
    .endif
    movea.l [IntegerInput],a0
    move.w #1,[a0]
    movea.l [PointInput],a5
    .if TOS_VERSION < $104
    move.w [a5]+,[PointerX]
    move.w [a5],[PointerY]
    .else
    move.w [a5]+,d5
    move.w [a5],d4
    move.w d4,[a7]
    move.w d5,-[a7]
    jsr [SetPointerPlace]
    .endif

    ; It waits. The pointer is shown however often it was hidden.
    .if TOS_VERSION >= $104
    addq.l #2,a7
    .endif
    tst.w [LocatorMode]
    bne Look
    move.w #1,[PointerHides]
    jsr [ShowPointer]
    WaitForPress:
    jsr [AskLocator]
    .if TOS_VERSION < $104
    move.w d0,[Frame::ANSWER,a6]
    cmp.w #1,d0
    bne WaitForPress
    .else
    and.w #1,d0
    beq WaitForPress
    .endif
    movea.l [CallControl],a5
    move.w #1,[ControlArray::OUTPUT_WORDS,a5]
    move.w #1,[ControlArray::OUTPUT_POINTS,a5]
    move.w [InputCharacter],d0
    and.w #$FF,d0
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    movea.l [PointOutput],a5
    move.w [X1],[a5]+
    move.w [Y1],[a5]
    jsr [HidePointer]
    bra.w Return
    Look:
    .if TOS_VERSION < $104
    jsr [AskLocator]
    move.w d0,[Frame::ANSWER,a6]
    movea.l [CallControl],a5
    move.w #1,[ControlArray::OUTPUT_POINTS,a5]
    clr.w [ControlArray::OUTPUT_WORDS,a5]
    move.w [Frame::ANSWER,a6],d0
    bra GoToAnswer
    Nothing:
    clr.w [ControlArray::OUTPUT_POINTS,a5]
    .else
    clr.w d7
    clr.w d6
    jsr [AskLocator]
    bra GoToAnswer
    Nothing:
    .endif
    bra SetCounts
    Pressed:
    .if TOS_VERSION < $104
    clr.w [ControlArray::OUTPUT_POINTS,a5]
    move.w #1,[ControlArray::OUTPUT_WORDS,a5]
    .else
    moveq #1,d6
    .endif
    move.w [InputCharacter],d0
    and.w #$FF,d0
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    bra SetCounts
    Moved:
    .if TOS_VERSION >= $104
    moveq #1,d7
    .endif
    movea.l [PointOutput],a5
    move.w [X1],[a5]+
    move.w [Y1],[a5]
    bra SetCounts
    MovedAndPressed:
    .if TOS_VERSION < $104
    move.w #1,[ControlArray::OUTPUT_WORDS,a5]
    .else
    moveq #1,d7
    moveq #1,d6
    move.w [InputCharacter],d0
    and.w #$FF,d0
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    .endif
    movea.l [PointOutput],a5
    move.w [X1],[a5]+
    move.w [Y1],[a5]
    .if TOS_VERSION < $104
    bra SetCounts
    .endif
    bra SetCounts
    GoToAnswer:
    tst.w d0
    beq Nothing
    cmp.w #1,d0
    beq Pressed
    cmp.w #2,d0
    beq Moved
    cmp.w #3,d0
    beq MovedAndPressed
    SetCounts:
    .if TOS_VERSION >= $104
    movea.l [CallControl],a5
    move.w d7,[ControlArray::OUTPUT_POINTS,a5]
    move.w d6,[ControlArray::OUTPUT_WORDS,a5]
    .endif
    Return:
    tst.l [a7]+
    .if TOS_VERSION < $104
    movem.l [a7]+,a5
    .else
    movem.l [a7]+,d4-d7/a5
    .endif
    unlk a6
    rts
.endproc

;; The VDI's function 122, `v_show_c`: shows the mouse's pointer. When asked to by a word of 0, it does so however often
;; the pointer was hidden.
.proc ShowPointerCall
    link a6,#-4
    movea.l [IntegerInput],a0
    tst.w [a0]
    bne Show
    tst.w [PointerHides]
    beq Show
    move.w #1,[PointerHides]
    Show:
    jsr [ShowPointer]
    unlk a6
    rts
.endproc

;; The VDI's function 123, `v_hide_c`: hides the mouse's pointer.
.proc HidePointerCall
    link a6,#-4
    jsr [HidePointer]
    unlk a6
    rts
.endproc

.if TOS_VERSION < $104
;; The VDI's function 124, `vq_mouse`: answers with the mouse's buttons and the pointer's place.
;; Uses: d0, a0-a1
.proc SampleMouse
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [IntegerOutput],a0
    move.w [PointerButtons],[a0]
    movea.l [CallControl],a5
    move.w #1,[ControlArray::OUTPUT_WORDS,a5]
    move.w #1,[ControlArray::OUTPUT_POINTS,a5]
    movea.l [PointOutput],a5
    move.w [PointerX],[a5]+
    move.w [PointerY],[a5]
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc
.endif

;; The VDI's function 29, `vrq_valuator` and `vsm_valuator`: does nothing, as there is no valuator.
.proc GetValuator
    link a6,#-4
    unlk a6
    rts
.endproc

;; The VDI's function 30, `vrq_choice` and `vsm_choice`: asks for the choice device, which there isn't one of. Because
;; of <AskValuator>, the answer is always 1. In TOS 1.02 <AskValuator> doesn't set D0, so the call may wait for ever or
;; answer what D0 had.
.proc GetChoice
    .enum Frame
        LOCALS = -6
        ANSWER = -2
    .endenum
    link a6,#Frame::LOCALS
    tst.w [ChoiceMode]
    bne Look
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    Wait:
    jsr [AskValuator]
    cmp.w #1,d0
    bne Wait
    move.w [InputCharacter],d0
    and.w #$FF,d0
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    bra Return
    Look:
    jsr [AskValuator]
    move.w d0,[Frame::ANSWER,a6]
    movea.l [CallControl],a0
    move.w [Frame::ANSWER,a6],[ControlArray::OUTPUT_WORDS,a0]
    cmpi.w #1,[Frame::ANSWER,a6]
    bne TestAnswer
    move.w [InputCharacter],d0
    and.w #$FF,d0
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    bra Return
    TestAnswer:
    cmpi.w #2,[Frame::ANSWER,a6]
    bne Return
    move.w [InputCharacter],d0
    and.w #$FF,d0
    movea.l [IntegerOutput],a1
    move.w d0,[2,a1]
    Return:
    unlk a6
    rts
.endproc

;; The VDI's function 31, `vrq_string` and `vsm_string`: reads characters from the keyboard. When asked to wait, it does
;; so up to Control-M or as many characters as the call allows, and otherwise it takes the ones that are there. With a
;; number below 0, the answer has the keys' numbers in the words' high bytes, and Control-M doesn't end the wait, as its
;; word is compared whole.
.proc GetText
    .enum Frame
        LOCALS = -$C
        KEPT_BITS = -8
        MOST = -4
        COUNT = -2
    .endenum
    link a6,#Frame::LOCALS
    move.w #255,[Frame::KEPT_BITS,a6]
    movea.l [IntegerInput],a0
    move.w [a0],[Frame::MOST,a6]

    ; A negative number asks for the keys' numbers too, and its opposite is how many.
    tst.w [Frame::MOST,a6]
    bge TestMode
    move.w [Frame::MOST,a6],d0
    neg.w d0
    move.w d0,[Frame::MOST,a6]
    move.w #$FFFF,[Frame::KEPT_BITS,a6]
    TestMode:
    tst.w [StringMode]
    bne TakeWaiting
    clr.w [InputCharacter]
    clr.w [Frame::COUNT,a6]
    bra TestEnd
    Wait:
    jsr [AskKeyboard]
    tst.w d0
    beq Wait
    move.w [InputCharacter],d0
    and.w [Frame::KEPT_BITS,a6],d0
    move.w d0,[InputCharacter]
    movea.w [Frame::COUNT,a6],a1
    adda.l a1,a1
    adda.l [IntegerOutput],a1
    move.w d0,[a1]
    addq.w #1,[Frame::COUNT,a6]
    TestEnd:
    move.w [Frame::COUNT,a6],d0
    cmp.w [Frame::MOST,a6],d0
    bge LeaveOutReturn
    cmpi.w #13,[InputCharacter]
    bne Wait

    ; Control-M doesn't count.
    LeaveOutReturn:
    cmpi.w #13,[InputCharacter]
    bne SetCount
    subq.w #1,[Frame::COUNT,a6]
    SetCount:
    movea.l [CallControl],a0
    move.w [Frame::COUNT,a6],[ControlArray::OUTPUT_WORDS,a0]
    bra Return
    TakeWaiting:
    clr.w [Frame::COUNT,a6]
    bra TestCount
    TakeNext:
    move.w [InputCharacter],d0
    and.w [Frame::KEPT_BITS,a6],d0
    movea.w [Frame::COUNT,a6],a1
    adda.l a1,a1
    adda.l [IntegerOutput],a1
    move.w d0,[a1]
    addq.w #1,[Frame::COUNT,a6]
    TestCount:
    move.w [Frame::COUNT,a6],d0
    cmp.w [Frame::MOST,a6],d0
    bge SetCountToo
    jsr [AskKeyboard]
    tst.w d0
    bne TakeNext
    SetCountToo:
    movea.l [CallControl],a0
    move.w [Frame::COUNT,a6],[ControlArray::OUTPUT_WORDS,a0]
    Return:
    unlk a6
    rts
.endproc

;; The VDI's function 128, `vq_key_s`: tells which of the keyboard's shift keys are down.
.proc GetShiftKeysCall
    link a6,#-4
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    jsr [AskShiftKeys]
    move.w d0,-[a7]
    movea.l [IntegerOutput],a0
    move.w [a7]+,[a0]
    unlk a6
    rts
.endproc

;; The VDI's function 32, `vswr_mode`: sets how to draw, <WriteModes> and 1.
.proc SetWriteMode
    ; D7: the mode.
    link a6,#0
    movem.l d6-d7,-[a7]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a0
    move.w [a0],d7
    subq.w #1,d7
    cmp.w #3,d7
    bgt TestMode
    clr.w d0
    bra TestMode2
    TestMode:
    moveq #1,d0
    TestMode2:
    tst.w d7
    blt SetMode
    clr.w d1
    bra SetMode2
    SetMode:
    moveq #1,d1
    SetMode2:
    or.w d1,d0
    beq SetWriteMode
    clr.w d7
    SetWriteMode:
    movea.l [CurrentWorkstation],a0
    move.w d7,d0
    move.w d0,[Workstation::WRITE_MODE,a0]
    addq.w #1,d0
    movea.l [IntegerOutput],a1
    move.w d0,[a1]
    tst.l [a7]+
    movem.l [a7]+,d7
    unlk a6
    rts
.endproc

;; The VDI's function 33, `vsin_mode`: sets how an input device answers, <InputMode> and 1. The device is 1 for the
;; locator, 2 for the valuator, 3 for the choice device and 4 for the keyboard.
.proc SetInputMode
    ; D7: the mode.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerInput],a5
    move.w [2,a5],d7
    movea.l [IntegerOutput],a0
    move.w d7,[a0]
    subq.w #1,d7
    move.w [a5],d0
    bra GoToDevice
    NoDevice:
    bra Return
    SetLocator:
    move.w d7,[LocatorMode]
    bra Return
    SetValuator:
    move.w d7,[ValuatorMode]
    bra Return
    SetChoice:
    move.w d7,[ChoiceMode]
    bra Return
    SetKeyboard:
    move.w d7,[StringMode]
    bra Return
    .if TOS_VERSION < $104
    bra Return
    .endif
    GoToDevice:
    cmp.w #4,d0
    bhi Return
    asl.w #2,d0
    movea.w d0,a0
    adda.l #InputModeParts,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The VDI's function 115, `vqin_mode`: tells how an input device answers. The answer is <InputMode>, one less than what
;; `vsin_mode` was given.
.proc GetInputMode
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    movea.l [IntegerOutput],a5
    movea.l [IntegerInput],a0
    move.w [a0],d0
    bra GoToDevice
    NoDevice:
    bra Return
    TellLocator:
    move.w [LocatorMode],[a5]
    bra Return
    TellValuator:
    move.w [ValuatorMode],[a5]
    bra Return
    TellChoice:
    move.w [ChoiceMode],[a5]
    bra Return
    TellKeyboard:
    move.w [StringMode],[a5]
    .if TOS_VERSION < $104
    bra Return
    .endif
    bra Return
    GoToDevice:
    cmp.w #4,d0
    bhi Return
    asl.w #2,d0
    movea.w d0,a0
    adda.l #InputModeAnswers,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    tst.l [a7]+
    movem.l [a7]+,a5
    unlk a6
    rts
.endproc

;; The VDI's function 104, `vsf_perimeter`: sets whether filled shapes get an outline.
.proc SetFillOutline
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [CurrentWorkstation],a4
    movea.l [IntegerOutput],a5
    movea.l [IntegerInput],a0
    tst.w [a0]
    bne SetOutlinesFills
    clr.w [a5]
    clr.w [Workstation::OUTLINES_FILLS,a4]
    bra SetOutputWords
    SetOutlinesFills:
    move.w #1,[a5]
    move.w #1,[Workstation::OUTLINES_FILLS,a4]
    SetOutputWords:
    movea.l [CallControl],a0
    move.w #1,[ControlArray::OUTPUT_WORDS,a0]
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 113, `vsl_udsty`: sets the program's own pattern for lines.
.proc SetOwnLineStyle
    link a6,#-4
    movea.l [CurrentWorkstation],a0
    movea.l [IntegerInput],a1
    move.w [a1],[Workstation::OWN_LINE_STYLE,a0]
    unlk a6
    rts
.endproc

;; The VDI's function 129, `vs_clip`: sets the rectangle to draw in, cut to the screen, or that there is none.
.proc SetClip
    ; D6: the edge.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [CurrentWorkstation],a4
    movea.l [IntegerInput],a0
    move.w [a0],[Workstation::CLIPS,a4]
    beq ClipToScreen
    movea.l [PointInput],a5

    ; The corners may come in any order.
    move.w #1,[a7]
    move.l a5,-[a7]
    bsr.w OrderCorners
    addq.l #4,a7
    move.w [a5]+,d6
    tst.w d6
    bge SetClipLeft
    clr.w d0
    bra SetClipLeft2
    SetClipLeft:
    move.w d6,d0
    SetClipLeft2:
    move.w d0,[Workstation::CLIP_LEFT,a4]
    move.w [a5]+,d6
    tst.w d6
    bge SetClipTop
    clr.w d0
    bra SetClipTop2
    SetClipTop:
    move.w d6,d0
    SetClipTop2:
    move.w d0,[Workstation::CLIP_TOP,a4]
    move.w [a5]+,d6
    cmp.w [DeviceTable],d6
    ble SetClipRight
    move.w [DeviceTable],d0
    bra SetClipRight2
    SetClipRight:
    move.w d6,d0
    SetClipRight2:
    move.w d0,[Workstation::CLIP_RIGHT,a4]
    move.w [a5],d6
    cmp.w [LastLine],d6
    ble SetClipBottom
    move.w [LastLine],d0
    bra SetClipBottom2
    SetClipBottom:
    move.w d6,d0
    SetClipBottom2:
    move.w d0,[Workstation::CLIP_BOTTOM,a4]
    bra Return
    ClipToScreen:
    clr.w [Workstation::CLIPS,a4]
    clr.w [Workstation::CLIP_LEFT,a4]
    clr.w [Workstation::CLIP_TOP,a4]
    move.w [DeviceTable],[Workstation::CLIP_RIGHT,a4]
    move.w [LastLine],[Workstation::CLIP_BOTTOM,a4]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; Changes two corners of a rectangle, so that they are the left one and the right one, and orders their lines.
;; In: a7 = the stack, with the return address, the corners' address, a long, and 1 to have the upper line first or 0 to
;;   have the lower one first, a word
.proc OrderCorners
    .enum Frame
        CORNERS = 8
        IS_TOP_FIRST = $C
    .endenum
    ; D6: whether it is top first. D7: the number.
    link a6,#0
    movem.l d5-d7/a4-a5,-[a7]
    movea.l [Frame::CORNERS,a6],a5
    movea.l [Frame::CORNERS,a6],a4
    addq.l #4,a4
    move.w [a5],d0
    cmp.w [a4],d0
    ble OrderLines
    move.w [a5],d7
    move.w [a4],[a5]
    move.w d7,[a4]
    OrderLines:
    addq.l #2,a5
    addq.l #2,a4
    move.w [Frame::IS_TOP_FIRST,a6],d6
    tst.w d6
    bne TestIsTopFirst
    move.w [a5],d0
    cmp.w [a4],d0
    blt ExchangeLines
    TestIsTopFirst:
    cmp.w #1,d6
    bne Return
    move.w [a5],d0
    cmp.w [a4],d0
    ble Return
    ExchangeLines:
    move.w [a5],d7
    move.w [a4],[a5]
    move.w d7,[a4]
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 109, `vro_cpyfm`: copies a rectangle of a form to another one, with a rule for each pair of
;; pixels.
.proc CopyForm
    link a6,#-4
    move.w #1,[a7]
    move.l [PointInput],-[a7]
    bsr OrderCorners
    addq.l #4,a7
    move.w #1,[a7]
    move.l [PointInput],-[a7]
    addq.l #8,[a7]
    bsr OrderCorners
    addq.l #4,a7
    clr.w [CopiesTransparent]
    jsr [CopyRaster]
    unlk a6
    rts
.endproc

;; The VDI's function 121, `vrt_cpyfm`: copies a rectangle of a form of one plane to one with more, with colors for its
;; pixels.
.proc CopyFormInColors
    link a6,#-4
    move.w #1,[a7]
    move.l [PointInput],-[a7]
    bsr.w OrderCorners
    addq.l #4,a7
    move.w #1,[a7]
    move.l [PointInput],-[a7]
    addq.l #8,[a7]
    bsr.w OrderCorners
    addq.l #4,a7
    move.w #$FFFF,[CopiesTransparent]
    jsr [CopyRaster]
    unlk a6
    rts
.endproc

;; The VDI's function 114, `vr_recfl`: fills a rectangle.
.proc FillRectangle
    ; D7: the color.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    move.w #1,[a7]
    move.l [PointInput],-[a7]
    bsr.w OrderCorners
    addq.l #4,a7
    movea.l [CurrentWorkstation],a0
    move.w [Workstation::FILL_COLOR,a0],d7
    move.w d7,d0
    and.w #1,d0
    move.w d0,[ColorBit0]
    move.w d7,d0
    and.w #2,d0
    move.w d0,[ColorBit1]
    move.w d7,d0
    and.w #4,d0
    move.w d0,[ColorBit2]
    move.w d7,d0
    and.w #8,d0
    move.w d0,[ColorBit3]
    movea.l [PointInput],a5
    move.w [a5]+,[X1]
    move.w [a5]+,[Y1]
    move.w [a5]+,[X2]
    move.w [a5],[Y2]
    jsr [DrawRectangle]
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The VDI's function 1, `v_opnwk`: prepares the screen and the tables about it for the resolution, and opens the first
;; workstation. The number of the device says the resolution, see <SetScreenMode>.
.proc OpenScreen
    .enum Frame
        LOCALS = -$28
        RESOLUTION = -$28
        ASK_ANSWERS = -$26
        ASK_WORDS = -$1E
        ASK_CONTROL = -$1A
        KEPT_CONTROL = -$C
        KEPT_ANSWERS = -8
        KEPT_WORDS = -4
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a4-a5,-[a7]

    ; The tables start out as they are for the low resolution.
    movea.l #DeviceTableAtFirst,a5
    movea.l #DeviceTable,a4
    clr.w d7
    bra TestIndex
    RepeatStepIndex:
    move.w [a5]+,[a4]+
    addq.w #1,d7
    TestIndex:
    cmp.w #45,d7
    blt RepeatStepIndex
    movea.l #DeviceDetailsAtFirst,a5
    movea.l #DeviceDetails,a4
    clr.w d7
    bra TestIndex2
    RepeatStepIndex2:
    move.w [a5]+,[a4]+
    addq.w #1,d7
    TestIndex2:
    cmp.w #45,d7
    blt RepeatStepIndex2
    move.w [MostPoints],[DeviceMostPoints]
    movea.l #DeviceSizesAtFirst,a5
    movea.l #DeviceSizes,a4
    clr.w d7
    bra TestIndex3
    RepeatStepIndex3:
    move.w [a5]+,[a4]+
    addq.w #1,d7
    TestIndex3:
    cmp.w #12,d7
    blt RepeatStepIndex3

    ; The fonts' headers go to memory, where they can be changed.
    movea.l #Font8x8,a1
    movea.l #MiddleFont,a0
    moveq #44,d0
    Next:
    move.w [a1]+,[a0]+
    dbf d0,Next
    movea.l #Font8x16,a1
    movea.l #LargeFont,a0
    moveq #44,d0
    Next2:
    move.w [a1]+,[a0]+
    dbf d0,Next2
    move.l #MiddleFont,[MiddleFonts]
    jsr [SetScreenMode]

    ; What the middle resolution has differently.
    move.w d0,[Frame::RESOLUTION,a6]
    cmpi.w #2,[Frame::RESOLUTION,a6]
    bne TestHigh
    move.w #639,[DeviceTable]
    move.w #169,[PixelWidth]
    move.w #4,[DeviceColors]
    move.w #2,[DevicePlanes]
    bra SetWorkstation

    ; What the high resolution has differently.
    TestHigh:
    cmpi.w #3,[Frame::RESOLUTION,a6]
    bne SetWorkstation
    move.w #639,[DeviceTable]
    move.w #399,[LastLine]
    move.w #372,[PixelWidth]
    move.w #2,[DeviceColors]
    clr.w [DeviceHasColor]
    move.w #2,[DeviceShades]
    move.w #1,[DeviceBackgrounds]
    move.w #1,[DevicePlanes]
    clr.w [DeviceHasPalette]

    ; Its fonts are 9 and 10 points high, and the font with 16 lines is the one to start with.
    move.w #9,[MiddleFont + FontHeader::POINTS]
    move.w #10,[LargeFont + FontHeader::POINTS]
    eori.w #1 << FontFlag::IS_DEFAULT,[MiddleFont + FontHeader::FLAGS]
    ori.w #1 << FontFlag::IS_DEFAULT,[LargeFont + FontHeader::FLAGS]
    SetWorkstation:
    moveq #1,d0
    move.w d0,[FirstWorkstation + Workstation::HANDLE]
    movea.l [CallControl],a1
    move.w d0,[ControlArray::HANDLE,a1]
    move.l #FirstWorkstation,[CurrentWorkstation]
    clr.l [FirstWorkstation + Workstation::NEXT]
    move.w #$FFFF,[RoundWidth]
    jsr [StartFonts]
    jsr [SetDefaults]
    clr.w [LocatorMode]
    clr.w [ValuatorMode]
    clr.w [ChoiceMode]
    clr.w [StringMode]
    .if TOS_VERSION < $104
    move.w #1,[PointerHides]
    .endif

    ; The pointer starts in the middle.
    move.w [DeviceTable],d0
    ext.l d0
    divs #2,d0
    move.w d0,[PointerX]
    move.w [LastLine],d0
    ext.l d0
    divs #2,d0
    move.w d0,[PointerY]
    jsr [TakeScreen]

    ; The colors that <Palette> has now become those that were asked for: `vq_color` tells them.
    move.l [IntegerInput],[Frame::KEPT_WORDS,a6]
    move.l [IntegerOutput],[Frame::KEPT_ANSWERS,a6]
    move.l [CallControl],[Frame::KEPT_CONTROL,a6]
    lea [Frame::ASK_CONTROL,a6],a0
    move.l a0,[CallControl]
    lea [Frame::ASK_WORDS,a6],a0
    move.l a0,[IntegerInput]
    lea [Frame::ASK_ANSWERS,a6],a0
    move.l a0,[IntegerOutput]
    move.w #1,[Frame::ASK_WORDS + 2,a6]
    movea.l #RequestedColors,a4
    lea [Frame::ASK_ANSWERS + 2,a6],a5
    clr.w d7
    bra TestColor
    NextColor:
    move.w d7,[Frame::ASK_WORDS,a6]
    jsr [AskColor]
    move.w [a5],[a4]+
    move.w [2,a5],[a4]+
    move.w [4,a5],[a4]+
    addq.w #1,d7
    TestColor:
    cmp.w [DeviceColors],d7
    blt NextColor
    move.l [Frame::KEPT_CONTROL,a6],[CallControl]
    move.l [Frame::KEPT_WORDS,a6],[IntegerInput]
    move.l [Frame::KEPT_ANSWERS,a6],[IntegerOutput]
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 102, `vq_extnd`: answers what `v_opnwk` does, or when asked with a word that isn't 0, what else
;; there is to know about the screen.
.proc GetDetails
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a4-a5,-[a7]
    movea.l [CallControl],a5
    move.w #6,[ControlArray::OUTPUT_POINTS,a5]
    move.w #45,[ControlArray::OUTPUT_WORDS,a5]
    move.w #1,[AnswersSizes]
    movea.l [PointOutput],a5
    movea.l [IntegerInput],a0
    tst.w [a0]
    bne TellMore
    movea.l #DeviceSizes,a4
    clr.w d7
    bra TestIndex
    RepeatStepIndex:
    move.w [a4]+,[a5]+
    addq.w #1,d7
    TestIndex:
    cmp.w #12,d7
    blt RepeatStepIndex
    movea.l #DeviceTable,a4
    bra TellTable

    ; The rectangle to draw in, which is all of the points' answers that is used.
    TellMore:
    move.w [ClipLeft],[a5]+
    move.w [ClipTop],[a5]+
    move.w [ClipRight],[a5]+
    move.w [ClipBottom],[a5]+
    moveq #4,d7
    bra TestIndex2
    RepeatStepIndex2:
    clr.w [a5]+
    addq.w #1,d7
    TestIndex2:
    cmp.w #12,d7
    blt RepeatStepIndex2
    movea.l #DeviceDetails,a4
    TellTable:
    movea.l [IntegerOutput],a5
    clr.w d7
    bra TestIndex3
    RepeatStepIndex3:
    move.w [a4]+,[a5]+
    addq.w #1,d7
    TestIndex3:
    cmp.w #45,d7
    blt RepeatStepIndex3
    .if TOS_VERSION >= $102

    ; The seventh word is how many squares of 16 by 16 pixels can be copied in a second, 5000 instead of 1000 with the
    ; blitter.
    movea.l [IntegerInput],a0
    tst.w [a0]
    beq Return
    jsr [GetBlitterUse]
    and.w #1,d0
    beq WithoutBlitter
    movea.l [IntegerOutput],a0
    move.w #$1388,[$C,a0]
    bra Return
    WithoutBlitter:
    movea.l [IntegerOutput],a0
    move.w #1000,[$C,a0]
    .endif
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 2, `v_clswk`: closes the screen, and all workstations but the first.
.proc CloseScreen
    .enum Frame
        LOCALS = -8
        NEXT = -4
    .endenum
    link a6,#Frame::LOCALS
    tst.l [FirstWorkstation + Workstation::NEXT]
    beq DoGiveBackScreen
    move.l [FirstWorkstation + Workstation::NEXT],[CurrentWorkstation]
    RepeatSetNext:
    movea.l [CurrentWorkstation],a0
    move.l [Workstation::NEXT,a0],[Frame::NEXT,a6]
    move.l [CurrentWorkstation],[a7]
    move.w #73,-[a7]
    jsr [CallGemdosFromC]
    addq.l #2,a7
    move.l [Frame::NEXT,a6],[CurrentWorkstation]
    bne RepeatSetNext
    DoGiveBackScreen:
    jsr [GiveBackScreen]
    unlk a6
    rts
.endproc

;; The VDI's function 6, `v_pline`: draws lines from each point to the next. Lines of one pixel can have a pattern, and
;; wider ones are filled shapes.
.proc DrawLines
    ; D7: the index.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [CurrentWorkstation],a5
    move.w [Workstation::LINE_STYLE,a5],d7
    cmp.w #6,d7
    bge UseOwnStyle
    movea.w d7,a0
    adda.l a0,a0
    movea.l #LineStyles,a1
    move.w [0,a0,a1.l],d0
    bra SetStyle
    UseOwnStyle:
    move.w [Workstation::OWN_LINE_STYLE,a5],d0
    SetStyle:
    move.w d0,[LineMask]

    ; The color's bits.
    move.w [Workstation::LINE_COLOR,a5],d7
    move.w d7,d0
    and.w #1,d0
    move.w d0,[ColorBit0]
    move.w d7,d0
    and.w #2,d0
    move.w d0,[ColorBit1]
    move.w d7,d0
    and.w #4,d0
    move.w d0,[ColorBit2]
    move.w d7,d0
    and.w #8,d0
    move.w d0,[ColorBit3]
    cmpi.w #1,[Workstation::LINE_WIDTH,a5]
    bne DrawWide
    bsr.w DrawPolyline
    movea.l [CurrentWorkstation],a5

    ; An arrow at either end.
    move.w [Workstation::LINE_START,a5],d0
    or.w [Workstation::LINE_END,a5],d0
    and.w #1,d0
    beq Skip
    bsr.w DrawArrows
    Skip:
    bra Return
    DrawWide:
    bsr.w DrawWideLines
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The VDI's function 7, `v_pmarker`: draws a marker at each point, with the lines from <MarkerLists>. The settings for
;; lines are changed meanwhile.
.proc DrawMarkers
    .enum Frame
        LOCALS = -$3C
        PLACES = -$3C
        CORNERS = -$38
        SCALE = -$36
        KEPT_POINTS = -$34
        NEXT_LINE = -$30
        KEPT_END = -$2A
        KEPT_START = -$28
        KEPT_WIDTH = -$26
        KEPT_COLOR = -$24
        KEPT_STYLE = -$22
        LINE_POINTS = -$20
        Y = -$C
        X = -$A
        POINTS = -8
        LINES = -6
        LINE = -4
        POINT = -2
    .endenum
    ; D7: the index.
    link a6,#Frame::LOCALS
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [CurrentWorkstation],a3
    move.w [Workstation::LINE_STYLE,a3],[Frame::KEPT_STYLE,a6]
    move.w [Workstation::LINE_COLOR,a3],[Frame::KEPT_COLOR,a6]
    move.w [Workstation::LINE_WIDTH,a3],[Frame::KEPT_WIDTH,a6]
    move.w [Workstation::LINE_START,a3],[Frame::KEPT_START,a6]
    move.w [Workstation::LINE_END,a3],[Frame::KEPT_END,a6]
    clr.w [Workstation::LINE_STYLE,a3]
    move.w [Workstation::MARKER_COLOR,a3],[Workstation::LINE_COLOR,a3]
    move.w #1,[Workstation::LINE_WIDTH,a3]
    clr.w [Workstation::LINE_START,a3]
    clr.w [Workstation::LINE_END,a3]

    ; It draws within the rectangle, or within the screen without one.
    move.w #1,[Clips]
    move.w [Workstation::MARKER_SCALE,a3],[Frame::SCALE,a6]
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_POINTS,a0],[Frame::POINTS,a6]
    move.l [PointInput],d0
    move.l d0,[Frame::KEPT_POINTS,a6]
    move.l d0,[Frame::PLACES,a6]
    lea [Frame::LINE_POINTS,a6],a0
    move.l a0,[PointInput]
    clr.w [Frame::POINT,a6]
    bra.w TestPoint
    NextPoint:
    movea.l [Frame::PLACES,a6],a5
    move.w [a5]+,[Frame::X,a6]
    move.w [a5]+,[Frame::Y,a6]
    move.l a5,[Frame::PLACES,a6]
    movea.l [CurrentWorkstation],a0
    movea.w [Workstation::MARKER_KIND,a0],a0
    adda.l a0,a0
    adda.l a0,a0
    adda.l #MarkerLists,a0
    movea.l [a0],a4
    move.w [a4]+,[Frame::LINES,a6]
    clr.w [Frame::LINE,a6]
    bra TestLine
    NextLine:
    movea.l [CallControl],a0
    move.w [a4]+,d0
    move.w d0,[ControlArray::INPUT_POINTS,a0]
    move.w d0,[Frame::CORNERS,a6]
    lea [Frame::LINE_POINTS,a6],a5
    clr.w d7
    bra TestCorner
    NextCorner:
    move.w [a4]+,d0
    muls [Frame::SCALE,a6],d0
    add.w [Frame::X,a6],d0
    move.w d0,[a5]+
    move.w [a4]+,d0
    muls [Frame::SCALE,a6],d0
    add.w [Frame::Y,a6],d0
    move.w d0,[a5]+
    addq.w #1,d7
    TestCorner:
    cmp.w [Frame::CORNERS,a6],d7
    blt NextCorner
    move.l a4,[Frame::NEXT_LINE,a6]
    bsr.w DrawLines
    movea.l [Frame::NEXT_LINE,a6],a4
    addq.w #1,[Frame::LINE,a6]
    TestLine:
    move.w [Frame::LINE,a6],d0
    cmp.w [Frame::LINES,a6],d0
    blt NextLine
    addq.w #1,[Frame::POINT,a6]
    TestPoint:
    move.w [Frame::POINT,a6],d0
    cmp.w [Frame::POINTS,a6],d0
    blt.w NextPoint
    move.l [Frame::KEPT_POINTS,a6],[PointInput]
    movea.l [CurrentWorkstation],a3
    move.w [Frame::KEPT_STYLE,a6],[Workstation::LINE_STYLE,a3]
    move.w [Frame::KEPT_COLOR,a6],[Workstation::LINE_COLOR,a3]
    move.w [Frame::KEPT_WIDTH,a6],[Workstation::LINE_WIDTH,a3]
    move.w [Frame::KEPT_START,a6],[Workstation::LINE_START,a3]
    move.w [Frame::KEPT_END,a6],[Workstation::LINE_END,a3]
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 9, `v_fillarea`: fills a polygon.
.proc FillPolygonCall
    link a6,#-4
    bsr.w FillPolygon
    unlk a6
    rts
.endproc

;; The VDI's function 11: draws one of ten shapes, by the number in <ControlArray::SUBFUNCTION>.
.proc DrawShape
    .enum Frame
        LOCALS = -6
        KEPT_END = -6
        KEPT_START = -4
        SHAPE = -2
    .endenum
    link a6,#Frame::LOCALS
    movem.l d7/a4-a5,-[a7]
    movea.l [CallControl],a0
    move.w [ControlArray::SUBFUNCTION,a0],[Frame::SHAPE,a6]
    movea.l [PointInput],a5
    movea.l [CurrentWorkstation],a4
    tst.w [Frame::SHAPE,a6]
    ble.w Return
    cmpi.w #11,[Frame::SHAPE,a6]
    bge.w Return
    subq.w #1,[Frame::SHAPE,a6]
    move.w [Frame::SHAPE,a6],d0
    bra.w GoToShape

    ; `v_bar`: a filled rectangle, with an outline if that is set.
    Bar:
    jsr [FillRectangle]
    movea.l [CurrentWorkstation],a0
    cmpi.w #1,[Workstation::OUTLINES_FILLS,a0]
    bne Skip
    move.w #$FFFF,[LineMask]
    movea.l [PointInput],a5
    move.w [6,a5],d0
    move.w d0,[$E,a5]
    move.w d0,[$A,a5]
    move.w [2,a5],d0
    move.w d0,[$12,a5]
    move.w d0,[6,a5]
    move.w [4,a5],[8,a5]
    move.w [a5],d0
    move.w d0,[$10,a5]
    move.w d0,[$C,a5]
    movea.l [CallControl],a0
    move.w #5,[ControlArray::INPUT_POINTS,a0]
    bsr.w DrawPolyline
    Skip:
    bra.w Return

    ; `v_arc` and `v_pieslice`.
    Arc:
    bsr.w DrawCircleArc
    bra.w Return

    ; `v_circle`. Its height makes up for pixels that aren't square.
    Circle:
    move.w [a5],[CenterX]
    move.w [2,a5],[CenterY]
    move.w [8,a5],[RadiusX]
    move.w [PixelHeight],[a7]
    move.w [PixelWidth],-[a7]
    move.w [RadiusX],-[a7]
    jsr [Scale]
    addq.l #4,a7
    move.w d0,[RadiusY]
    move.w #ANGLE_360,[ArcSpan]
    clr.w [ArcStart]
    move.w #ANGLE_360,[ArcEnd]
    bsr.w SetArcSteps
    bsr.w DrawArc
    bra.w Return

    ; `v_ellipse`. With coordinates that count from the bottom, the second radius is made a distance from the screen's
    ; last line.
    Ellipse:
    move.w [a5],[CenterX]
    move.w [2,a5],[CenterY]
    move.w [4,a5],[RadiusX]
    move.w [6,a5],[RadiusY]
    cmpi.w #2,[Workstation::RAW_POINTS,a4]
    bge FillEllipse
    move.w [LastLine],d0
    sub.w [RadiusY],d0
    move.w d0,[RadiusY]
    FillEllipse:
    move.w #ANGLE_360,[ArcSpan]
    clr.w [ArcStart]
    clr.w [ArcEnd]
    bsr.w SetArcSteps
    bsr.w DrawArc
    bra Return

    ; `v_ellarc` and `v_ellpie`.
    EllipseArc:
    bsr.w DrawEllipseArc
    bra Return

    ; `v_rbox`: a rectangle with round corners, whose lines get no special ends.
    RoundedBox:
    move.w [Workstation::LINE_START,a4],[Frame::KEPT_START,a6]
    clr.w [Workstation::LINE_START,a4]
    move.w [Workstation::LINE_END,a4],[Frame::KEPT_END,a6]
    clr.w [Workstation::LINE_END,a4]
    bsr.w DrawRoundedBox
    movea.l [CurrentWorkstation],a4
    move.w [Frame::KEPT_START,a6],[Workstation::LINE_START,a4]
    move.w [Frame::KEPT_END,a6],[Workstation::LINE_END,a4]
    bra Return

    ; `v_rfbox`: the same, filled.
    RoundedBar:
    bsr.w DrawRoundedBox
    bra Return

    ; `v_justified`: text that is made as wide as asked for.
    Text:
    jsr [DrawJustified]
    bra Return
    .if TOS_VERSION < $104
    bra Return
    .endif
    GoToShape:
    cmp.w #9,d0
    bhi Return
    asl.w #2,d0
    movea.w d0,a0
    adda.l #ShapeParts,a0
    movea.l [a0],a0
    jmp [a0]
    Return:
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 35, `vql_attributes`: tells the style, the color and how to draw, and as a point the width.
.proc GetLineSettings
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [IntegerOutput],a5
    movea.l [CurrentWorkstation],a4
    move.w [Workstation::LINE_STYLE,a4],d0
    addq.w #1,d0
    move.w d0,[a5]+
    movea.w [Workstation::LINE_COLOR,a4],a0
    adda.l a0,a0
    adda.l #ProgramColors,a0
    move.w [a0],[a5]+
    move.w [WriteMode],d0
    addq.w #1,d0
    move.w d0,[a5]
    movea.l [PointOutput],a5
    move.w [Workstation::LINE_WIDTH,a4],[a5]+
    clr.w [a5]
    movea.l [CallControl],a5
    move.w #1,[ControlArray::OUTPUT_POINTS,a5]
    move.w #3,[ControlArray::OUTPUT_WORDS,a5]
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 36, `vqm_attributes`: tells the kind, the color and how to draw, and as a point the height. The
;; kind is 1 less than what `vsm_type` was given.
.proc GetMarkerSettings
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [IntegerOutput],a5
    movea.l [CurrentWorkstation],a4
    move.w [Workstation::MARKER_KIND,a4],[a5]+
    movea.w [Workstation::MARKER_COLOR,a4],a0
    adda.l a0,a0
    adda.l #ProgramColors,a0
    move.w [a0],[a5]+
    move.w [WriteMode],d0
    addq.w #1,d0
    move.w d0,[a5]
    movea.l [PointOutput],a5
    clr.w [a5]+
    move.w [Workstation::MARKER_HEIGHT,a4],[a5]
    movea.l [CallControl],a5
    move.w #3,[ControlArray::OUTPUT_WORDS,a5]
    move.w #1,[ControlArray::OUTPUT_POINTS,a5]
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc

;; The VDI's function 37, `vqf_attributes`: tells the kind, the color, the pattern, how to draw and whether there is an
;; outline.
.proc GetFillSettings
    link a6,#0
    movem.l d7/a4-a5,-[a7]
    movea.l [IntegerOutput],a5
    movea.l [CurrentWorkstation],a4
    move.w [Workstation::FILL_KIND,a4],[a5]+
    movea.w [Workstation::FILL_COLOR,a4],a0
    adda.l a0,a0
    adda.l #ProgramColors,a0
    move.w [a0],[a5]+
    move.w [Workstation::FILL_INDEX,a4],d0
    addq.w #1,d0
    move.w d0,[a5]+
    move.w [WriteMode],d0
    addq.w #1,d0
    move.w d0,[a5]+
    move.w [Workstation::OUTLINES_FILLS,a4],[a5]
    movea.l [CallControl],a0
    move.w #5,[ControlArray::OUTPUT_WORDS,a0]
    tst.l [a7]+
    movem.l [a7]+,a4-a5
    unlk a6
    rts
.endproc
