; retrocore: style=strict
;; TOS 1.04: THE VDI'S WORKSTATIONS
;;
;; What a new workstation starts with, and the opening and closing of those that share the screen with the first one.
;; Tos.asm describes the system as a whole.

;; Sets the settings of <CurrentWorkstation> as the call that opens it asks for, and answers with <DeviceTable> and
;; <DeviceSizes>. The words are the device's number, the lines' style and color, the marker and its color, the typeface,
;; which doesn't count here, the text's color, what to fill with, its pattern and color, and which way the coordinates
;; count.
.proc SetDefaults
    ; D7: the value.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    movea.l [IntegerInput],a5
    addq.l #2,a5
    movea.l [CurrentWorkstation],a3

    ; The lines' style. For 0 it becomes -1, and lines get the word before <LineStyles> as their pattern: <MostPoints>,
    ; $0200, a dot in every 16 pixels.
    move.w [a5]+,d7
    cmp.w #7,d7
    bgt UseFirstStyle
    tst.w d7
    bge UseStyle
    UseFirstStyle:
    clr.w d0
    bra SetStyle
    UseStyle:
    move.w d7,d0
    subq.w #1,d0
    SetStyle:
    move.w d0,[Workstation::LINE_STYLE,a3]
    move.w [a5]+,d7
    cmp.w [DeviceColors],d7
    bge UseColor1
    tst.w d7
    bge SetLineColor
    UseColor1:
    moveq #1,d7
    SetLineColor:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorNumbers,a0
    move.w [a0],[Workstation::LINE_COLOR,a3]
    move.w [a5]+,d7
    subq.w #1,d7
    cmp.w #6,d7
    bge UseStar
    tst.w d7
    bge UseKind
    UseStar:
    moveq #2,d0
    bra SetKind
    UseKind:
    move.w d7,d0
    SetKind:
    move.w d0,[Workstation::MARKER_KIND,a3]
    move.w [a5]+,d7
    cmp.w [DeviceColors],d7
    bge UseColor1ForMarkers
    tst.w d7
    bge SetMarkerColor
    UseColor1ForMarkers:
    moveq #1,d7
    SetMarkerColor:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorNumbers,a0
    move.w [a0],[Workstation::MARKER_COLOR,a3]
    addq.l #2,a5
    move.w [a5]+,d7
    cmp.w [DeviceColors],d7
    bge UseColor1ForText
    tst.w d7
    bge SetTextColor
    UseColor1ForText:
    moveq #1,d7
    SetTextColor:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorNumbers,a0
    move.w [a0],[Workstation::TEXT_COLOR,a3]
    move.w [LowestMarker],[Workstation::MARKER_HEIGHT,a3]
    move.w #1,[Workstation::MARKER_SCALE,a3]
    move.w [a5]+,d7
    cmp.w #4,d7
    bgt UseHollow
    tst.w d7
    bge UseFillKind
    UseHollow:
    clr.w d0
    bra SetFillKind
    UseFillKind:
    move.w d7,d0
    SetFillKind:
    move.w d0,[Workstation::FILL_KIND,a3]

    ; The number of the pattern isn't made one less, as `vsf_style` does it: the workstation starts with the pattern
    ; after the one that was asked for.
    move.w [a5]+,d7
    cmpi.w #FillKind::PATTERN,[Workstation::FILL_KIND,a3]
    bne TestHatch
    cmp.w #24,d7
    bgt UseFirstPattern
    cmp.w #1,d7
    bge UsePattern
    UseFirstPattern:
    moveq #1,d0
    bra KeepPattern
    UsePattern:
    move.w d7,d0
    KeepPattern:
    move.w d0,d7
    bra SetPattern
    TestHatch:
    cmp.w #12,d7
    bgt UseFirstHatch
    cmp.w #1,d7
    bge UseHatch
    UseFirstHatch:
    moveq #1,d0
    bra KeepHatch
    UseHatch:
    move.w d7,d0
    KeepHatch:
    move.w d0,d7
    SetPattern:
    move.w d7,[Workstation::FILL_INDEX,a3]
    move.w [a5]+,d7
    cmp.w [DeviceColors],d7
    bge UseColor1ToFill
    tst.w d7
    bge SetFillColor
    UseColor1ToFill:
    moveq #1,d7
    SetFillColor:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #ColorNumbers,a0
    move.w [a0],[Workstation::FILL_COLOR,a3]
    move.w [a5],[Workstation::RAW_POINTS,a3]
    bsr.w ChoosePattern

    ; What a call can't ask for.
    clr.w [Workstation::WRITE_MODE,a3]
    move.w [ThinnestLine],[Workstation::LINE_WIDTH,a3]
    clr.w [Workstation::LINE_START,a3]
    clr.w [Workstation::LINE_END,a3]
    move.w #1,[Workstation::OUTLINES_FILLS,a3]
    clr.w [Workstation::CLIP_LEFT,a3]
    clr.w [Workstation::CLIP_TOP,a3]
    move.w [DeviceTable],[Workstation::CLIP_RIGHT,a3]
    move.w [LastLine],[Workstation::CLIP_BOTTOM,a3]
    clr.w [Workstation::CLIPS,a3]
    move.l [DefaultFont],[Workstation::FONT,a3]
    clr.l [Workstation::LOADED_FONTS,a3]
    move.w [SecondTextRoom],[Workstation::EFFECT_BUFFER_2,a3]
    move.l #TextRoom,[Workstation::EFFECT_BUFFER,a3]
    move.w [FontCount],[Workstation::FONT_COUNT,a3]
    clr.w [Workstation::TEXT_EFFECTS,a3]
    clr.w [Workstation::SCALES_TEXT,a3]
    clr.w [Workstation::TEXT_ALIGN_X,a3]
    clr.w [Workstation::TEXT_ALIGN_Y,a3]
    clr.w [a3]
    clr.w [Workstation::SIZES_IN_POINTS,a3]

    ; The program's own pattern starts out as <OwnPatternAtFirst>.
    movea.l #OwnPatternAtFirst,a4
    lea [Workstation::OWN_PATTERN,a3],a5
    clr.w d7
    bra TestWord
    NextWord:
    move.w [a4]+,[a5]+
    addq.w #1,d7
    TestWord:
    cmp.w #16,d7
    blt NextWord
    clr.w [Workstation::PATTERN_PLANES,a3]
    move.w [LineStyles],[Workstation::OWN_LINE_STYLE,a3]

    ; The answers.
    movea.l [CallControl],a5
    move.w #6,[ControlArray::OUTPUT_POINTS,a5]
    move.w #45,[ControlArray::OUTPUT_WORDS,a5]
    movea.l [IntegerOutput],a5
    movea.l #DeviceTable,a4
    clr.w d7
    bra TestAnswer
    NextAnswer:
    move.w [a4]+,[a5]+
    addq.w #1,d7
    TestAnswer:
    cmp.w #45,d7
    blt NextAnswer
    movea.l [PointOutput],a5
    movea.l #DeviceSizes,a4
    clr.w d7
    bra TestSize
    NextSize:
    move.w [a4]+,[a5]+
    addq.w #1,d7
    TestSize:
    cmp.w #12,d7
    blt NextSize
    move.w #1,[AnswersSizes]
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 100, `v_opnvwk`: opens a workstation on the screen that the first one has. The handle is 0 when
;; there isn't enough memory.
.proc OpenWorkstation
    ; D7: the handle.
    link a6,#0
    movem.l d6-d7/a3-a5,-[a7]
    move.l #Workstation::SIZE,[a7]
    move.w #72,-[a7]
    jsr [CallGemdosFromC]
    addq.l #2,a7
    movea.l d0,a5
    move.l a5,d0
    bne FindNumber
    movea.l [CallControl],a0
    clr.w [ControlArray::HANDLE,a0]
    bra Return

    ; The first number that isn't in use, if the list is in order. As the new workstation goes behind the one with a
    ; higher number, the list gets out of order when a number below another is free again, and a later call can then
    ; give out one that is in use.
    FindNumber:
    moveq #1,d7
    movea.l #FirstWorkstation,a4
    bra TestNumber
    NextNumber:
    addq.w #1,d7
    tst.l [Workstation::NEXT,a4]
    beq Insert
    movea.l [Workstation::NEXT,a4],a4
    TestNumber:
    cmp.w [Workstation::HANDLE,a4],d7
    beq NextNumber
    Insert:
    tst.l [Workstation::NEXT,a4]
    bne InsertBetween
    move.l a5,d0
    move.l d0,[Workstation::NEXT,a4]
    move.l d0,[CurrentWorkstation]
    clr.l [Workstation::NEXT,a5]
    bra Start
    InsertBetween:
    movea.l [Workstation::NEXT,a4],a3
    move.l a5,d0
    move.l d0,[Workstation::NEXT,a4]
    move.l d0,[CurrentWorkstation]
    move.l a3,[Workstation::NEXT,a5]
    Start:
    movea.l [CallControl],a0
    move.w d7,d0
    move.w d0,[ControlArray::HANDLE,a0]
    move.w d0,[Workstation::HANDLE,a5]
    bsr.w SetDefaults
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a3-a5
    unlk a6
    rts
.endproc

;; The VDI's function 101, `v_clsvwk`: closes a workstation and gives back its memory. The first one stays.
.proc CloseWorkstation
    ; D7: the handle.
    link a6,#0
    movem.l d6-d7/a5,-[a7]
    movea.l [CurrentWorkstation],a0
    move.w [Workstation::HANDLE,a0],d7
    cmp.w #1,d7
    beq Return
    movea.l #FirstWorkstation,a5
    bra TestNext
    Next:
    movea.l [Workstation::NEXT,a5],a5
    TestNext:
    movea.l [Workstation::NEXT,a5],a0
    cmp.w [Workstation::HANDLE,a0],d7
    bne Next
    movea.l [CurrentWorkstation],a0
    move.l [Workstation::NEXT,a0],[Workstation::NEXT,a5]
    move.l [CurrentWorkstation],[a7]
    move.w #73,-[a7]
    jsr [CallGemdosFromC]
    addq.l #2,a7
    Return:
    tst.l [a7]+
    movem.l [a7]+,d7/a5
    unlk a6
    rts
.endproc

;; The VDI's function 112, `vsf_udpat`: sets the program's own pattern to fill with: 16 words for all planes, or 16 for
;; each plane. With another number of words it does nothing.
.proc SetOwnPattern
    ; D6: the words. D7: the index.
    link a6,#0
    movem.l d5-d7/a3-a5,-[a7]
    movea.l [CurrentWorkstation],a3
    movea.l [CallControl],a0
    move.w [ControlArray::INPUT_WORDS,a0],d6
    cmp.w #16,d6
    bne TestPlanes
    clr.w [Workstation::PATTERN_PLANES,a3]
    bra Copy
    TestPlanes:
    move.w [DevicePlanes],d0
    asl.w #4,d0
    cmp.w d0,d6
    bne ToReturn
    move.w #1,[Workstation::PATTERN_PLANES,a3]
    bra Copy
    ToReturn:
    clr.w d0
    bra Return
    Copy:
    movea.l [IntegerInput],a5
    lea [Workstation::OWN_PATTERN,a3],a4
    clr.w d7
    bra TestEnd
    NextWord:
    move.w [a5]+,[a4]+
    addq.w #1,d7
    TestEnd:
    cmp.w d6,d7
    blt NextWord
    Return:
    tst.l [a7]+
    movem.l [a7]+,d6-d7/a3-a5
    unlk a6
    rts
.endproc
