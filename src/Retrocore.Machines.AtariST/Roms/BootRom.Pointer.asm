; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: THE POINTER
;;
;; The mouse's reports from the keyboard, and the pointer on the screen: an arrow, or a bee while a disk is tried. What
;; is under the pointer is kept in <SavedDots> while it is there. BootRom.asm describes the program as a whole.

;; Sets the routines for the mouse and the first pointer.
.proc StartPointer
    lea [NoButtonRoutine],a0
    move.l a0,[ButtonRoutine]
    move.l #FindBox,[MoveRoutine]
    move.l #MovePointer,[PointerRoutine]
    move.l [PointerShape],-[a7]
    move.l #BeeShape,[PointerShape]
    bsr.w SetPointerShape
    move.l [a7]+,[PointerShape]
    moveq #0,d0
    move.b d0,[MouseButtons]
    move.b d0,[PointerBusy]
    move.b d0,[PointerMoved]
    ; Falls into NoButtonRoutine.
.endproc

;; What <ButtonRoutine> leads to: nothing is done with the buttons.
.proc NoButtonRoutine
    rts
.endproc

;; Takes a report of the mouse's movement, in the keyboard's interrupt: the buttons, and the mouse's place, which it
;; keeps on the screen.
;; In: A0 = the report's address
.proc HandleMouse
    andi.b #$FF - BUTTONS_CHANGED,[MouseButtons]
    tst.b [PointerBusy]
    bne.w Busy
    movem.l d0-d7/a0-a6,-[a7]
    move.b [a0],d0
    move.b d0,d1
    andi.b #MOUSE_REPORT,d1
    cmpi.b #MOUSE_REPORT,d1
    bne.w Done

    ; The report has the right button in bit 0. <MouseButtons> has the left one there.
    andi.w #BUTTONS,d0
    lsr.b #1,d0
    bcc IsSwapped
    bset #1,d0
    IsSwapped:
    move.b [MouseButtons],d1
    andi.w #BUTTONS,d1
    cmp.b d1,d0
    beq SameButtons

    ; A button has changed.
    move.w d1,-[a7]
    movea.l [ButtonRoutine],a1
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    jsr [a1]
    move [a7]+,sr
    move.w [a7]+,d1
    move.w d0,[LastButtons]
    eor.b d0,d1
    ror.b #2,d1
    or.b d1,d0
    move.b d0,[MouseButtons]

    ; Has the mouse moved?
    SameButtons:
    move.b [1,a0],d0
    or.b [2,a0],d0
    bne Moved
    bclr #MOUSE_MOVED_BIT,[MouseButtons]
    bra Done
    Moved:
    bset #MOUSE_MOVED_BIT,[MouseButtons]
    move.w [MouseColumn],d0
    move.b [1,a0],d1
    ext.w d1
    add.w d1,d0
    move.w [MouseLine],d1
    move.b [2,a0],d3
    ext.w d3
    add.w d3,d1
    bsr KeepOnScreen

    ; The routine for the place, <FindBox>, and then the pointer's.
    movea.l [MoveRoutine],a1
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    jsr [a1]
    move [a7]+,sr
    bsr KeepOnScreen
    move.w d0,[MouseColumn]
    move.w d1,[MouseLine]
    movea.l [PointerRoutine],a1
    move sr,-[a7]
    ori #INTERRUPT_BITS,sr
    jsr [a1]
    move [a7]+,sr
    Done:
    movem.l [a7]+,d0-d7/a0-a6
    Busy:
    rts
.endproc

;; Keeps a place on the screen.
;; In: D0 = the column; D1 = the line
;; Out: D0 = the column; D1 = the line
.proc KeepOnScreen
    tst.w d0
    bge NotLeft
    clr.w d0
    bra HasColumn
    NotLeft:
    cmp.w [LastColumn],d0
    ble HasColumn
    move.w [LastColumn],d0
    HasColumn:
    tst.w d1
    bge NotAbove
    clr.w d1
    rts
    NotAbove:
    cmp.w [LastLine],d1
    ble Done
    move.w [LastLine],d1
    Done:
    rts
.endproc

;; Draws the pointer, and keeps what is under it in <SavedDots>. A pointer over an edge of the screen is drawn in part.
;; In: D0 = the column of the dot that points; D1 = its line
.proc DrawPointer
    ; D2 becomes the place in <PointerWriters>: 0 for both words that the pointer can be in, 8 for the right one alone,
    ; at the screen's left edge, and 16 for the left one alone, at the right edge.
    clr.w d2
    bclr #SAVED_LONGS_BIT,[PointerSaved]
    sub.w [PointColumn],d0
    bcs AtLeft
    move.w [LastColumn],d3
    sub.w #POINTER_SIZE - 1,d3
    cmp.w d3,d0
    bhi AtRight
    bset #SAVED_LONGS_BIT,[PointerSaved]
    bra HasPlace
    AtLeft:
    add.w #POINTER_SIZE,d0
    move.w #POINTER_IN_RIGHT,d2
    bra HasPlace
    AtRight:
    move.w #POINTER_IN_LEFT,d2

    ; D5 becomes the lines to draw, and A0 the first of them.
    HasPlace:
    lea [PointerLines],a0
    sub.w [PointLine],d1
    bcs AtTop
    move.w [LastLine],d3
    sub.w #POINTER_SIZE - 1,d3
    cmp.w d3,d1
    bhi AtBottom
    moveq #POINTER_SIZE,d5
    bra HasLines
    AtTop:
    move.w d1,d5
    add.w #POINTER_SIZE,d5
    asl.w #2,d1
    suba.w d1,a0
    clr.w d1
    bra HasLines
    AtBottom:
    move.w [LastLine],d5
    sub.w d1,d5
    addq.w #1,d5

    ; The place on the screen, and the routine that shifts the lines, by up to eight dots to the left or the right.
    HasLines:
    bsr.w FindDot
    movea.l [_v_bas_ad],a1
    adda.w d1,a1
    lea [ShiftRight],a3
    move.w d0,d6
    cmp.w #LONG_SHIFT,d6
    bcs HasShifter
    lea [ShiftLeft],a3
    move.w #WORD_DOTS,d6
    sub.w d0,d6
    HasShifter:
    movea.l [PointerWriters,pc,d2.w],a5
    movea.l [PointerWriters + 4,pc,d2.w],a6
    move.w [Planes],d2
    move.w d2,d3
    add.w d3,d3
    move.w [LineBytes],d4
    move.l a1,[SavedPlace]
    move.w d5,[SavedLines]
    lea [SavedDots],a2

    ; A plane at a time.
    bset #SAVED_BIT,[PointerSaved]
    move.l a1,d7
    clr.w d0
    move.w d5,d1
    bra DrawPlane::Test
.endproc

;; The routines of <PointerWriters> for one of the three cases.
;; Parameters:
;;   draw = the routine that writes a line's words, once they are mixed
;;   next = the routine that goes on with the next line, first for the first one
.macro PointerCase draw, next
    Long draw
    Long next
.endmacro

;; The routines that draw the pointer's lines, by the words that it is in: both, only the right one, or only the left
;; one.
PointerWriters:
    PointerCase WriteBoth::Draw, WriteBoth::Next
    PointerCase WriteRight::Draw, WriteRight::Next
    PointerCase WriteLeft::Draw, WriteLeft::Next

;; Draws the pointer in a plane, by the mask's and the shape's bits for it, and goes on with the next. This is the rest
;; of <DrawPointer>.
;; In: D0 = the plane; D2 = the planes left
.proc DrawPlane
    btst d0,[ShapeColor + 1]
    beq ShapeColor0
    lea [MixClearSet],a4
    btst d0,[MaskColor + 1]
    beq HasColors
    lea [MixSetSet],a4
    bra HasColors
    ShapeColor0:
    lea [MixClearClear],a4
    btst d0,[MaskColor + 1]
    beq HasColors
    lea [MixSetClear],a4

    ; The plane's lines.
    HasColors:
    movem.w d0-d2,-[a7]
    jsr [a6]
    movem.w [a7]+,d0-d2
    addq.w #1,d0
    move.w d1,d5
    lsl.w #2,d5
    suba.w d5,a0
    move.w d1,d5

    ; The next plane.
    addq.l #2,d7
    movea.l d7,a1
    Test:
    dbf d2,DrawPlane
    rts
.endproc

;; Draws the pointer's lines in two words of the screen.
.proc WriteBoth
    move.w [a1],d2
    swap d2
    move.w [0,a1,d3.w],d2
    move.l d2,[a2]+
    jmp [a3]
    Draw:
    move.w d2,[0,a1,d3.w]
    swap d2
    move.w d2,[a1]
    adda.w d4,a1
    Next:
    dbf d5,WriteBoth
    rts
.endproc

;; Draws the pointer's lines in the right word, at the screen's left edge.
.proc WriteRight
    move.w [a1],d2
    move.w d2,[a2]+
    jmp [a3]
    Draw:
    move.w d2,[a1]
    adda.w d4,a1
    Next:
    dbf d5,WriteRight
    rts
.endproc

;; Draws the pointer's lines in the left word, at the screen's right edge.
.proc WriteLeft
    move.w [a1],d2
    move.w d2,[a2]+
    swap d2
    jmp [a3]
    Draw:
    swap d2
    move.w d2,[a1]
    adda.w d4,a1
    Next:
    dbf d5,WriteLeft
    rts
.endproc

;; Puts a line of the mask in D0 and one of the shape in D1, for a pointer that starts eight dots or more into a word:
;; they are shifted from the right word to the left by D6 dots.
.proc ShiftLeft
    moveq #0,d0
    move.w [a0]+,d0
    rol.l d6,d0
    moveq #0,d1
    move.w [a0]+,d1
    rol.l d6,d1
    jmp [a4]
.endproc

;; Puts a line of the mask in D0 and one of the shape in D1, for a pointer that starts less than eight dots into a word:
;; they are shifted from the left word to the right by D6 dots.
.proc ShiftRight
    moveq #0,d0
    move.w [a0]+,d0
    swap d0
    ror.l d6,d0
    moveq #0,d1
    move.w [a0]+,d1
    swap d1
    ror.l d6,d1
    jmp [a4]
.endproc

;; Mixes a line for a plane where the mask's color and the shape's have a 0.
.proc MixClearClear
    not.l d0
    and.l d0,d2
    not.l d1
    and.l d1,d2
    jmp [a5]
.endproc

;; Mixes a line for a plane where the mask's color has a 1 and the shape's a 0.
.proc MixSetClear
    or.l d0,d2
    not.l d1
    and.l d1,d2
    jmp [a5]
.endproc

;; Mixes a line for a plane where the mask's color has a 0 and the shape's a 1.
.proc MixClearSet
    not.l d0
    and.l d0,d2
    or.l d1,d2
    jmp [a5]
.endproc

;; Mixes a line for a plane where both colors have a 1.
.proc MixSetSet
    or.l d0,d2
    or.l d1,d2
    jmp [a5]
.endproc

;; Puts back what was under the pointer, if it is on the screen.
.proc RemovePointer
    bclr #SAVED_BIT,[PointerSaved]
    beq.w Done
    move.w [SavedLines],d4
    move.w d4,d2
    subq.w #1,d2
    move.w [LineBytes],d3
    movea.l [SavedPlace],a0
    lea [SavedDots],a1
    move.w [Planes],d5
    subq.w #2,d5
    bhi FourPlanes
    btst #SAVED_LONGS_BIT,[PointerSaved]
    bne NextLong
    NextWord:
    move.w [a1]+,[a0]
    adda.w d3,a0
    dbf d2,NextWord
    rts
    NextLong:
    move.l [a1]+,[a0]
    adda.w d3,a0
    dbf d2,NextLong
    rts

    ; Four planes: A1 to A4 go through a plane's dots each.
    FourPlanes:
    add.w d4,d4
    movea.l a0,a5
    btst #SAVED_LONGS_BIT,[PointerSaved]
    bne TwoWords
    movea.l a1,a2
    adda.w d4,a2
    movea.l a2,a3
    adda.w d4,a3
    movea.l a3,a4
    adda.w d4,a4
    NextWords:
    move.w [a1]+,[a0]+
    move.w [a2]+,[a0]+
    move.w [a3]+,[a0]+
    move.w [a4]+,[a0]
    adda.w d3,a5
    movea.l a5,a0
    dbf d2,NextWords
    rts
    TwoWords:
    add.w d4,d4
    movea.l a1,a2
    adda.w d4,a2
    movea.l a2,a3
    adda.w d4,a3
    movea.l a3,a4
    adda.w d4,a4
    NextLongs:
    move.w [a1]+,[a0]+
    move.w [a2]+,[a0]+
    move.w [a3]+,[a0]+
    move.w [a4]+,[a0]+
    move.w [a1]+,[a0]+
    move.w [a2]+,[a0]+
    move.w [a3]+,[a0]+
    move.w [a4]+,[a0]
    adda.w d3,a5
    movea.l a5,a0
    dbf d2,NextLongs
    Done:
    rts
.endproc

;; Takes the pointer from the screen, until <ShowPointer> is called as often as this.
;; Keeps: A6
.proc HidePointer
    addq.b #1,[PointerBusy]
    addq.w #1,[PointerHidden]
    cmpi.w #1,[PointerHidden]
    bne Done
    move.l a6,-[a7]
    bsr.w RemovePointer
    movea.l [a7]+,a6
    Done:
    subq.b #1,[PointerBusy]
    rts
.endproc

;; Shows the pointer again, if it was hidden once.
;; Keeps: A6
.proc ShowPointer
    addq.b #1,[PointerBusy]
    subq.w #1,[PointerHidden]
    bgt Done
    bmi SetCount
    move.w [MouseColumn],d0
    move.w [MouseLine],d1
    move.l a6,-[a7]
    bsr.w DrawPointer
    movea.l [a7]+,a6
    SetCount:
    clr.w [PointerHidden]
    Done:
    subq.b #1,[PointerBusy]
    rts
.endproc

;; Has the pointer drawn at another place at the next vertical blanking.
;; In: D0 = the column; D1 = the line
.proc MovePointer
    lea [PointerColumn],a0
    move.w d0,[a0]+
    move.w d1,[a0]+
    move.b #1,[a0]
    rts
.endproc

;; Draws the pointer at its new place, at a vertical blanking.
.proc MovePointerNow
    tst.b [PointerBusy]
    bne Done
    tst.w [PointerHidden]
    bne Done
    bclr #MOVED_BIT,[PointerMoved]
    beq Done
    movem.l d0-d7/a0-a6,-[a7]
    lea [PointerColumn],a0
    move.w [a0]+,d0
    move.w [a0],d1
    movem.w d0-d1,-[a7]
    bsr.w RemovePointer
    movem.w [a7]+,d0-d1
    bsr.w DrawPointer
    movem.l [a7]+,d0-d7/a0-a6
    Done:
    rts
.endproc

;; Takes over the shape at <PointerShape>.
.proc SetPointerShape
    movea.l [PointerShape],a0
    lea [PointColumn],a1
    move.w [a0]+,d0
    and.w #POINTER_SIZE - 1,d0
    move.w d0,[PointColumn]
    move.w [a0]+,d0
    and.w #POINTER_SIZE - 1,d0
    move.w d0,[PointLine]

    ; The planes aren't needed. The colors become bits for the planes, and a color that the screen doesn't have becomes
    ; 0 for the mask and 1 for the shape.
    addq.w #2,a0
    move.w [a0]+,d0
    cmp.w [Colors],d0
    bmi HasMaskColor
    moveq #0,d0
    HasMaskColor:
    lea [ColorBits],a1
    add.w d0,d0
    move.w [0,a1,d0.w],[MaskColor]
    move.w [a0]+,d0
    cmp.w [Colors],d0
    bmi HasColor
    moveq #1,d0
    HasColor:
    add.w d0,d0
    move.w [0,a1,d0.w],[ShapeColor]

    ; The mask and the shape go line by line.
    moveq #POINTER_SIZE - 1,d0
    lea [PointerLines],a1
    NextLine:
    move.w [a0]+,[a1]+
    move.w [2 * POINTER_SIZE - 2,a0],[a1]+
    dbf d0,NextLine
    move.b #1,[PointerMoved]
    rts
.endproc

;; Finds out which of the <Boxes> the pointer is in, as the mouse moves.
;; In: D0 = the column; D1 = the line
;; Out: PointerOver = the boxes
.proc FindBox
    clr.b d2
    cmp.w [Boxes],d0
    bcs Done
    cmp.w [Boxes + 2],d0
    bhi Done
    cmp.w [Boxes + 4],d1
    bcs Done
    cmp.w [Boxes + 6],d1
    bhi Done
    bset #IN_OUTER_BOX_BIT,d2
    cmp.w [InnerBox],d0
    bcs Done
    cmp.w [InnerBox + 2],d0
    bhi Done
    cmp.w [InnerBox + 4],d1
    bcs Done
    cmp.w [InnerBox + 6],d1
    bhi Done
    bset #IN_INNER_BOX_BIT,d2
    Done:
    move.b d2,[PointerOver]
    rts
.endproc

    ; Not used.
    .dbyt 0, $0101

;; The start of a pointer's shape for <SetPointerShape>. 16 words of its mask follow, and then 16 of the shape.
;; Parameters:
;;   column = the column of the dot that points
;;   line = the line of the dot that points
;;   planes = the number of planes, which isn't used
;;   maskColor = the color of the mask
;;   color = the color of the shape
.macro PointerHeader column, line, planes, maskColor, color
    .dbyt column, line, planes, maskColor, color
.endmacro

;; The arrow.
ArrowShape:
    PointerHeader 1, 2, 1, 0, 1
    ; The mask.
    .dbyt %1100000000000000
    .dbyt %1110000000000000
    .dbyt %1111000000000000
    .dbyt %1111100000000000
    .dbyt %1111110000000000
    .dbyt %1111111000000000
    .dbyt %1111111100000000
    .dbyt %1111111110000000
    .dbyt %1111111111000000
    .dbyt %1111111111100000
    .dbyt %1111111000000000
    .dbyt %1110111100000000
    .dbyt %1100111100000000
    .dbyt %1000011110000000
    .dbyt %0000011110000000
    .dbyt %0000001110000000
    ; The shape.
    .dbyt %0000000000000000
    .dbyt %0100000000000000
    .dbyt %0110000000000000
    .dbyt %0111000000000000
    .dbyt %0111100000000000
    .dbyt %0111110000000000
    .dbyt %0111111000000000
    .dbyt %0111111100000000
    .dbyt %0111111110000000
    .dbyt %0111110000000000
    .dbyt %0110110000000000
    .dbyt %0100011000000000
    .dbyt %0000011000000000
    .dbyt %0000001100000000
    .dbyt %0000001100000000
    .dbyt %0000000000000000

;; The bee, which means that the program is busy.
BeeShape:
    PointerHeader 1, 2, 1, 2, 1
    ; The mask.
    .dbyt %0001110001111110
    .dbyt %0001110011111111
    .dbyt %0001110011111111
    .dbyt %1110111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %0011111111111110
    .dbyt %0011111111111100
    .dbyt %0111111111111110
    .dbyt %1111111111111110
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111111111111
    .dbyt %1111111011111111
    .dbyt %0111110000111110
    ; The shape.
    .dbyt %0000100000000000
    .dbyt %0000100000111100
    .dbyt %0000000001100010
    .dbyt %0000011011000010
    .dbyt %1100011010000100
    .dbyt %0001100110001010
    .dbyt %0001101101010100
    .dbyt %0000011011100000
    .dbyt %0001110101011000
    .dbyt %0011001111111100
    .dbyt %0110000101100000
    .dbyt %0100001011011110
    .dbyt %0100010011011000
    .dbyt %0100101001010110
    .dbyt %0011010000010100
    .dbyt %0000000000000000
