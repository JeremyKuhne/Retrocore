; retrocore: style=strict
;; TOS: COPYING A RECTANGLE OF PIXELS
;;
;; The VDI's functions `vro_cpyfm` and `vrt_cpyfm`, the line-A instruction for the same with a program's own block, and
;; the copy with the blitter. Tos.PlainCopy.asm has the copy without it. Tos.asm describes the system as a whole.

;; The line-A routine 14: copies a rectangle of a form to another form. With <CopiesTransparent> 0 it does what
;; `vro_cpyfm` is for, and otherwise `vrt_cpyfm`. When the target is the screen, it keeps to the rectangle to draw in.
;; In: CallControl = the call, with the two forms' addresses (<MemoryForm>); IntegerInput = the rule (<LogicRules>),
;;   with 16 added when <PatternPlace>'s pattern masks the source, or 1 to 4, which is <WriteModes> with 1 added, and
;;   then the color of the pixels that are set and that of the others; PointInput = the source's two corners and the
;;   target's
;; Uses: none
.proc CopyRaster
    ; D2: the rule. D4 and D5: the bytes across the source and the target. D6 and D7: their addresses.
    movem.l d0-d7/a0-a5,-[a7]
    link a6,#CopyJob::WIDTH
    movea.l [IntegerInput],a2
    move.w [CopyChoice::RULE,a2],d2
    suba.l a3,a3

    ; The pattern. It has 16 lines of a word, and with <PatternPlanes> 16 for each plane.
    bclr #PATTERN_RULE,d2
    beq GetForms
    movea.l [PatternPlace],a3
    moveq #0,d0
    tst.w [PatternPlanes]
    beq SetPattern
    moveq #32,d0
    SetPattern:
    move.w d0,[CopyJob::PATTERN_PLANE,a6]
    move.w #2,[CopyJob::PATTERN_LINE,a6]
    move.w #30,[CopyJob::PATTERN_MASK,a6]
    GetForms:
    move.l a3,[CopyJob::PATTERN,a6]

    ; The forms, or the screen.
    movea.l [CallControl],a3
    movea.l [ControlArray::FIRST,a3],a5
    movea.l [ControlArray::SECOND,a3],a4
    move.l [MemoryForm::ADDRESS,a5],d6
    bne HasSource
    move.l [_v_bas_ad],d6
    move.w [ScreenPlanes],d0
    move.w [FormBytes],d4
    bra GetTarget
    HasSource:
    move.w [MemoryForm::PLANES,a5],d0
    move.w [MemoryForm::LINE_WORDS,a5],d4
    add.w d4,d4
    mulu d0,d4
    GetTarget:
    move.l [MemoryForm::ADDRESS,a4],d7
    bne HasTarget
    move.l [_v_bas_ad],d7
    move.w [ScreenPlanes],d1
    move.w [FormBytes],d5
    bra TestPlanes
    HasTarget:
    move.w [MemoryForm::PLANES,a4],d1
    move.w [MemoryForm::LINE_WORDS,a4],d5
    add.w d5,d5
    mulu d1,d5

    ; The target has 1, 2 or 4 planes.
    TestPlanes:
    moveq #1 << 1 | 1 << 2 | 1 << 4,d3
    btst d1,d3
    beq.w Return
    move.w d1,[CopyJob::PLANES,a6]
    add.w d0,d0
    move.w d0,[CopyJob::SOURCE_STEP,a6]
    add.w d1,d1
    move.w d1,[CopyJob::TARGET_STEP,a6]
    move.w d4,[CopyJob::SOURCE_BYTES,a6]
    move.w d5,[CopyJob::TARGET_BYTES,a6]
    move.l d6,[CopyJob::SOURCE,a6]
    move.l d7,[CopyJob::TARGET,a6]
    moveq #2,d4
    moveq #2,d5
    tst.w [CopiesTransparent]
    beq.w UseOneRule

    ; A form of one plane in colors: the source is the same for all planes. A color that the screen hasn't got becomes
    ; 1.
    cmp.w #2,d0
    bne.w Return
    clr.w d4
    lea [ColorNumbers],a0
    move.w [CopyChoice::BACK_COLOR,a2],d6
    cmp.w [DeviceColors],d6
    bmi GetFrontColor
    moveq #1,d6
    GetFrontColor:
    add.w d6,d6
    move.w [0,a0,d6.w],d6
    move.w [CopyChoice::FRONT_COLOR,a2],d7
    cmp.w [DeviceColors],d7
    bmi TestMode
    moveq #1,d7
    TestMode:
    add.w d7,d7
    move.w [0,a0,d7.w],d7

    ; How to draw becomes rules for the plane's bits of the two colors. A color that isn't to be drawn is 0.
    cmp.w #WriteModes::REPLACE + 1,d2
    beq SetReplace
    cmp.w #WriteModes::TRANSPARENT + 1,d2
    beq SetTransparent
    cmp.w #WriteModes::INVERT + 1,d2
    beq SetInvert
    cmp.w #WriteModes::REVERSE_TRANSPARENT + 1,d2
    bne.w Return
    move.b #LogicRules::AND,[CopyJob::RULES,a6]
    move.b #LogicRules::OR_INVERTED,[CopyJob::RULE_01,a6]
    clr.w [CopyJob::FRONT_COLOR,a6]
    move.w d6,[CopyJob::BACK_COLOR,a6]
    bra SetPlanes
    SetTransparent:
    move.b #LogicRules::ERASE,[CopyJob::RULES,a6]
    move.b #LogicRules::OR,[CopyJob::RULE_10,a6]
    clr.w [CopyJob::BACK_COLOR,a6]
    move.w d7,[CopyJob::FRONT_COLOR,a6]
    bra SetPlanes
    SetReplace:
    move.w d6,[CopyJob::BACK_COLOR,a6]
    move.w d7,[CopyJob::FRONT_COLOR,a6]
    move.b #LogicRules::CLEAR,[CopyJob::RULES,a6]
    move.b #LogicRules::COPY_INVERTED,[CopyJob::RULE_01,a6]
    move.b #LogicRules::COPY,[CopyJob::RULE_10,a6]
    move.b #LogicRules::SET,[CopyJob::RULE_11,a6]
    bra SetPlanes
    SetInvert:
    clr.w [CopyJob::BACK_COLOR,a6]
    clr.w [CopyJob::FRONT_COLOR,a6]
    move.b #LogicRules::XOR,[CopyJob::RULES,a6]
    bra SetPlanes

    ; The other function has as many planes at the source as at the target, and one rule.
    UseOneRule:
    cmp.w #16,d2
    bcc.w Return
    cmp.w d0,d1
    bne.w Return
    clr.w [CopyJob::BACK_COLOR,a6]
    clr.w [CopyJob::FRONT_COLOR,a6]
    move.b d2,[CopyJob::RULES,a6]
    SetPlanes:
    move.w d4,[CopyJob::SOURCE_PLANE,a6]
    move.w d5,[CopyJob::TARGET_PLANE,a6]
    movea.l [PointInput],a2
    tst.w [Clips]
    beq TakeCorners
    tst.l [MemoryForm::ADDRESS,a4]
    beq Clip

    ; The width and the height are the source's. The target's last column and line are taken as they were given, so that
    ; a target of another size is copied wrongly, but with the rectangle to draw in, below, they are made from the
    ; source's.
    TakeCorners:
    move.w [CopyCorners::SOURCE_LEFT,a2],d0
    move.w [CopyCorners::SOURCE_TOP,a2],d1
    move.w [CopyCorners::TARGET_LEFT,a2],d2
    move.w [CopyCorners::TARGET_TOP,a2],d3
    move.w d0,[CopyJob::SOURCE_LEFT,a6]
    move.w d1,[CopyJob::SOURCE_TOP,a6]
    move.w d2,[CopyJob::TARGET_LEFT,a6]
    move.w d3,[CopyJob::TARGET_TOP,a6]
    move.w [CopyCorners::SOURCE_RIGHT,a2],d4
    move.w [CopyCorners::SOURCE_BOTTOM,a2],d5
    move.w d4,d6
    sub.w d0,d6
    addq.w #1,d6
    move.w d6,[CopyJob::WIDTH,a6]
    move.w d5,d7
    sub.w d1,d7
    addq.w #1,d7
    move.w d7,[CopyJob::HEIGHT,a6]
    move.w [CopyCorners::TARGET_RIGHT,a2],d6
    move.w [CopyCorners::TARGET_BOTTOM,a2],d7
    bra.w Copy

    ; What is cut off at the target is also left out at the source.
    Clip:
    move.w [CopyCorners::SOURCE_LEFT,a2],d0
    move.w [CopyCorners::TARGET_LEFT,a2],d2
    move.w [ClipLeft],d4
    cmp.w d4,d2
    bge SetLeft
    exg d4,d2
    sub.w d2,d4
    sub.w d4,d0
    SetLeft:
    move.w d0,[CopyJob::SOURCE_LEFT,a6]
    move.w d2,[CopyJob::TARGET_LEFT,a6]
    move.w [CopyCorners::SOURCE_RIGHT,a2],d6
    sub.w d0,d6
    add.w d2,d6
    move.w [ClipRight],d4
    cmp.w d4,d6
    ble ClipTopSide
    exg d4,d6
    ClipTopSide:
    move.w [CopyCorners::SOURCE_TOP,a2],d1
    move.w [CopyCorners::TARGET_TOP,a2],d3
    move.w [ClipTop],d4
    cmp.w d4,d3
    bge SetTop
    exg d4,d3
    sub.w d3,d4
    sub.w d4,d1
    SetTop:
    move.w d1,[CopyJob::SOURCE_TOP,a6]
    move.w d3,[CopyJob::TARGET_TOP,a6]
    move.w [CopyCorners::SOURCE_BOTTOM,a2],d7
    sub.w d1,d7
    add.w d3,d7
    move.w [ClipBottom],d4
    cmp.w d4,d7
    ble SetRight
    exg d4,d7
    SetRight:
    move.w d6,d4
    sub.w d2,d4
    move.w d4,[CopyJob::WIDTH,a6]
    addq.w #1,[CopyJob::WIDTH,a6]
    ble Return
    add.w d0,d4
    move.w d7,d5
    sub.w d3,d5
    move.w d5,[CopyJob::HEIGHT,a6]
    addq.w #1,[CopyJob::HEIGHT,a6]
    ble Return
    add.w d1,d5
    Copy:
    move.w d4,[CopyJob::SOURCE_RIGHT,a6]
    move.w d5,[CopyJob::SOURCE_BOTTOM,a6]
    move.w d6,[CopyJob::TARGET_RIGHT,a6]
    move.w d7,[CopyJob::TARGET_BOTTOM,a6]
    .if TOS_VERSION < $102
    bsr.w CopyWithoutBlitter
    .else
    movea.l [CopyFormRoutine],a5
    jsr [a5]
    .endif

    ; No answers.
    Return:
    movea.l [CallControl],a0
    clr.w [ControlArray::OUTPUT_POINTS,a0]
    clr.w [ControlArray::OUTPUT_WORDS,a0]
    unlk a6
    movem.l [a7]+,d0-d7/a0-a5
    rts
    .if TOS_VERSION < $102
    nop ; nothing gets here
    .elseif TOS_VERSION = $102
    rts ; nothing gets here
    .endif
.endproc

;; The line-A routine 7: copies a rectangle of pixels as a program's block says. The last 24 bytes of the block are for
;; the copy's own use. Without the blitter the block's planes, colors and pattern are changed too.
;; In: a6 = the block: <CopyJob>'s words up to <CopyJob::PATTERN_MASK>, and room for the rest
;; Uses: d0-d7, a0-a6
.proc CopyBits
    adda.w #-CopyJob::WIDTH,a6
    move.w [CopyJob::SOURCE_LEFT,a6],d0
    move.w [CopyJob::SOURCE_TOP,a6],d5
    move.w [CopyJob::TARGET_LEFT,a6],d2
    move.w [CopyJob::TARGET_TOP,a6],d7
    move.w d0,d4
    move.w d2,d6
    move.w [CopyJob::HEIGHT,a6],d1
    subq.w #1,d1
    add.w d1,d5
    add.w d1,d7
    move.w [CopyJob::WIDTH,a6],d1
    subq.w #1,d1
    add.w d1,d4
    add.w d1,d6
    move.w d4,[CopyJob::SOURCE_RIGHT,a6]
    move.w d5,[CopyJob::SOURCE_BOTTOM,a6]
    move.w d6,[CopyJob::TARGET_RIGHT,a6]
    move.w d7,[CopyJob::TARGET_BOTTOM,a6]
    .if TOS_VERSION >= $102
    movea.l [CopyFormRoutine],a5
    jmp [a5]
    .endif
.endproc

.if TOS_VERSION >= $102

    .byte "JIM LOVES JENEANE", 0

;; `FirstPixels` of the VDI again: for 0 to 16 pixels, a word with so many bits set, from the left.
CopyFirstPixels:
    .dbyt 0, $8000, $C000, $E000, $F000, $F800, $FC00, $FE00
    .dbyt $FF00, $FF80, $FFC0, $FFE0, $FFF0, $FFF8, $FFFC, $FFFE
    .dbyt $FFFF


;; Copies a rectangle of pixels with the blitter, one plane after the other. When the target has the higher address, it
;; goes from the end to the start, so that the two may overlap.
;; In: a6 = <CopyJob>, up to <CopyJob::PATTERN_MASK>, and with the last columns and lines of the source and the target;
;;   d0 = the first column to copy; d4 = the last; d2 = the first column to write; d6 = the last
;; Uses: d0-d7, a0-a5
.proc CopyWithBlitter
    ; D1: twice the entry of <CopyControls>. D3: the masks for the first word, in the high word, and the last. D4: the
    ; source's words less 1. D6: the target's words less 1. D7: how far the pixels move to the right.
    lea [BlitterControl & BUS_LINES],a5
    moveq #15,d1
    move.w d2,d5
    and.w d1,d5
    move.w d5,d7
    add.w d5,d5
    move.w [CopyFirstPixels,pc,d5.w],d3
    not.w d3
    swap d3
    move.w d6,d5
    and.w d1,d5
    add.w d5,d5
    move.w [CopyFirstPixels + 2,pc,d5.w],d3
    move.w d0,d5
    and.w d1,d5
    sub.w d5,d7
    lsr.w #4,d0
    lsr.w #4,d4
    lsr.w #4,d2
    lsr.w #4,d6
    move.w d4,d1
    sub.w d0,d4
    muls [CopyJob::SOURCE_STEP,a6],d1
    move.w [CopyJob::SOURCE_BOTTOM,a6],d5
    muls [CopyJob::SOURCE_BYTES,a6],d5
    add.l d1,d5

    ; The last words of the two.
    movea.l [CopyJob::SOURCE,a6],a2
    lea [0,a2,d5.l],a0
    move.w d6,d1
    sub.w d2,d6
    bgt GetTargetEnd
    move.l d3,d5
    swap d5
    and.l d5,d3
    GetTargetEnd:
    muls [CopyJob::TARGET_STEP,a6],d1
    move.w [CopyJob::TARGET_BOTTOM,a6],d5
    move.w d5,[CopyJob::PATTERN_PLACE,a6]
    muls [CopyJob::TARGET_BYTES,a6],d5
    add.l d1,d5
    movea.l [CopyJob::TARGET,a6],a3
    lea [0,a3,d5.l],a1

    ; From the start when the source has the higher address.
    moveq #0,d1
    cmpa.l a1,a0
    bgt GoForward
    bne SetMasks
    tst.w d7
    bge SetMasks
    GoForward:
    move.w d0,d1
    muls [CopyJob::SOURCE_STEP,a6],d1
    move.w [CopyJob::SOURCE_TOP,a6],d5
    muls [CopyJob::SOURCE_BYTES,a6],d5
    add.l d1,d5
    lea [0,a2,d5.l],a0
    move.w d2,d1
    muls [CopyJob::TARGET_STEP,a6],d1
    move.w [CopyJob::TARGET_TOP,a6],d5
    move.w d5,[CopyJob::PATTERN_PLACE,a6]
    muls [CopyJob::TARGET_BYTES,a6],d5
    add.l d1,d5
    lea [0,a3,d5.l],a1
    moveq #8,d1
    swap d3
    SetMasks:
    move.w #$FFFF,[BlitterMiddleMask - BlitterControl,a5]
    move.w d3,[BlitterFirstMask - BlitterControl,a5]
    swap d3
    move.w d3,[BlitterLastMask - BlitterControl,a5]
    move.w d6,d0
    addq.w #1,d0
    move.w d0,[BlitterColumns - BlitterControl,a5]
    tst.w d7
    bge TestSameWords
    addq.w #2,d1
    TestSameWords:
    cmp.w d4,d6
    bne GetSteps
    addq.w #4,d1

    ; The steps from a word to the next and from a line's end to the next line, negative when it goes from the end to
    ; the start.
    GetSteps:
    move.w [CopyJob::SOURCE_STEP,a6],d2
    move.w [CopyJob::TARGET_STEP,a6],d3
    move.w d4,d0
    muls d2,d4
    neg.w d4
    add.w [CopyJob::SOURCE_BYTES,a6],d4
    add.w d6,d0
    muls d3,d6
    neg.w d6
    add.w [CopyJob::TARGET_BYTES,a6],d6
    btst #3,d1
    bne SetSkips
    neg.w d2
    neg.w d3
    neg.w d4
    neg.w d6
    SetSkips:
    move.w d6,[BlitterTargetSkip - BlitterControl,a5]
    move.w d4,[BlitterSourceSkip - BlitterControl,a5]

    ; One word a line for both: the steps aren't used, but the source's sign tells the blitter to move the pixels to the
    ; left. When they don't move at all, it reads a word more.
    tst.w d0
    bne SetControl
    move.w d7,d2
    add.w #16,d1
    SetControl:
    and.w #LAST_PIXEL,d7
    or.w [CopyControls,pc,d1.w],d7
    move.w d3,[BlitterTargetStep - BlitterControl,a5]
    move.w d2,[BlitterSourceStep - BlitterControl,a5]
    bne CopyPlanes
    bset #7,d7
    bra CopyPlanes
.endproc


;; The control word and skew for <CopyWithBlitter>. Four each for the way from the end, for the way from the start and,
;; twice, for one word a line: for different numbers of words and pixels that move to the right or stay, for the same
;; and to the left, and the two for equal numbers of words.
CopyControls:
    .dbyt BLITTER_GO | BLITTER_SKIPS_LAST, BLITTER_GO | BLITTER_READ_AHEAD
    .dbyt BLITTER_GO | BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST, BLITTER_GO
    .dbyt BLITTER_GO | BLITTER_SKIPS_LAST, BLITTER_GO | BLITTER_READ_AHEAD
    .dbyt BLITTER_GO, BLITTER_GO | BLITTER_READ_AHEAD | BLITTER_SKIPS_LAST
    .dbyt BLITTER_GO, BLITTER_GO, BLITTER_GO, BLITTER_GO
    .dbyt BLITTER_GO, BLITTER_GO, BLITTER_GO, BLITTER_GO

;; Starts the blitter for each plane.
;; In: a0 = the source; a1 = the target; a5 = <BlitterControl>, whose masks and distances are set; a6 = <CopyJob>; d7 =
;;   the control word
;; Uses: d0-d7, a0-a4
.proc CopyPlanes
    movea.w [CopyJob::SOURCE_PLANE,a6],a2
    movea.w [CopyJob::TARGET_PLANE,a6],a3
    move.w [CopyJob::BACK_COLOR,a6],d2
    move.w [CopyJob::FRONT_COLOR,a6],d3
    move.w [CopyJob::HEIGHT,a6],d4
    move.w [CopyJob::PLANES,a6],d5
    move.w #BLITTER_SOURCE << 8,[BlitterInput - BlitterControl,a5]
    movea.l [CopyJob::PATTERN,a6],a4
    move.l a4,d6
    beq.w CountPlane
    ori.w #BLITTER_HALFTONE << 8,[BlitterInput - BlitterControl,a5]

    ; A pattern with 16 lines of a word is the blitter's halftone, which starts at the target's line. Without words for
    ; each plane it is only set once.
    move.w [CopyJob::PATTERN_LINE,a6],d0
    subq.w #2,d0
    bne CopyByLine
    move.w [CopyJob::PATTERN_MASK,a6],d0
    and.w #$FFFE,d0
    cmp.w #30,d0
    bne CopyByLine
    move.w [CopyJob::PATTERN_PLACE,a6],d0
    and.w #LAST_PIXEL,d0
    rol.w #8,d0
    or.w d0,d7
    move.w [CopyJob::PATTERN_PLANE,a6],d0
    bne TestPattern
    moveq #0,d6
    bra SetHalftone
    NextPlane:
    move.l a0,[BlitterSource - BlitterControl,a5]
    move.l a1,[BlitterTarget - BlitterControl,a5]
    move.w d4,[BlitterLines - BlitterControl,a5]
    clr.w d6
    lsr.w #1,d3
    addx.w d6,d6
    lsr.w #1,d2
    addx.w d6,d6
    move.b [CopyJob::RULES,a6,d6.w],[BlitterRule - BlitterControl,a5]
    move.w d7,[a5]
    adda.w a2,a0
    adda.w a3,a1
    .if TOS_VERSION < $104
    moveq #BLITTER_GO_BIT,d6
    Wait:
    bset d6,[a5]
    nop
    bne Wait
    .else
    Wait:
    tas [a5]
    nop
    bmi Wait
    .endif
    TestPattern:
    move.l a4,d6
    beq CountPlane
    SetHalftone:
    lea [BlitterHalftone - BlitterControl,a5],a5
    move.l [a4]+,[a5]+
    move.l [a4]+,[a5]+
    move.l [a4]+,[a5]+
    move.l [a4]+,[a5]+
    move.l [a4]+,[a5]+
    move.l [a4]+,[a5]+
    move.l [a4]+,[a5]+
    move.l [a4]+,[a5]+
    lea [BlitterControl - BlitterHalftone - 32,a5],a5
    movea.l d6,a4
    adda.w d0,a4
    CountPlane:
    dbf d5,NextPlane
    rts
.endproc

;; <CopyPlanes> with any other pattern: a line at a time, with a halftone of one word. It takes what <CopyPlanes> does,
;; and what that has set, <BlitterInput> too.
;; In: d2 = the background's color; d3 = the color; d4 = the lines; d5 = the planes; d6 = the low word of the pattern's
;;   address; a2, a3 = the bytes from a plane to the next, of the source and the target
;; Uses: d0-d7, a0-a4
.proc CopyByLine
    .if TOS_VERSION < $104
    ; D5's high word has the bit that starts the blitter.
    swap d5
    move.w #BLITTER_GO_BIT,d5
    .endif
    move.w [CopyJob::PATTERN_LINE,a6],d0
    move.w [CopyJob::PATTERN_PLACE,a6],d1
    muls d0,d1
    move.w d1,[CopyJob::PATTERN_PLACE,a6]
    move.w [CopyJob::PATTERN_MASK,a6],d1

    ; Going from the end to the start, the pattern has to go backwards too. But D6, which tells, isn't the target's
    ; distance from a line to the next any more, and has the pattern's address: it goes backwards when that has its bit
    ; 15 set.
    movea.l [CopyJob::PATTERN,a6],a4
    tst.w d6
    bge CountPlane
    neg.w d0
    bra CountPlane
    NextPlane:
    .if TOS_VERSION < $104
    swap d5
    .endif
    move.l a0,[BlitterSource - BlitterControl,a5]
    move.l a1,[BlitterTarget - BlitterControl,a5]
    clr.w d6
    lsr.w #1,d3
    addx.w d6,d6
    lsr.w #1,d2
    addx.w d6,d6
    move.b [CopyJob::RULES,a6,d6.w],[BlitterRule - BlitterControl,a5]
    swap d2
    swap d3
    move.w [CopyJob::PATTERN_PLACE,a6],d3
    moveq #1,d6
    bra CountLine
    NextLine:
    move.w d3,d2
    add.w d0,d3
    and.w d1,d2
    move.w [0,a4,d2.w],[BlitterHalftone - BlitterControl,a5]
    move.w d6,[BlitterLines - BlitterControl,a5]
    move.w d7,[a5]
    Wait:
    nop
    .if TOS_VERSION < $104
    bset d5,[a5]
    bne Wait
    .else
    tas [a5]
    bmi Wait
    .endif
    CountLine:
    dbf d4,NextLine
    adda.w a2,a0
    adda.w a3,a1
    adda.w [CopyJob::PATTERN_PLANE,a6],a4
    swap d2
    swap d3
    move.w [CopyJob::HEIGHT,a6],d4
    CountPlane:
    .if TOS_VERSION < $104
    swap d5
    .endif
    dbf d5,NextPlane
    .if TOS_VERSION >= $104
    rts
    .endif
    rts
.endproc

.endif
