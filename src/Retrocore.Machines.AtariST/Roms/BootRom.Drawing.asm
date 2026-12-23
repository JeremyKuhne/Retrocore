; retrocore: style=strict
;; THE FIRST ATARI ST'S BOOT ROM: DRAWING
;;
;; <DrawPicture> goes through a picture's list of commands. Nearly all of its routines do the same: they fill in the
;; parameters of a block (<Blit>) from the command's and have <CopyBlock> draw it. A0 has the address of the list's next
;; word, and A6 that of <BlockParameters>. BootRom.asm describes the program as a whole.

;; Draws a picture on the screen at <DrawnScreen>.
;; In: A0 = the address of the picture's list of commands
.proc DrawPicture
    lea [BlockParameters],a6
    ; Falls into NextCommand.
.endproc

;; Goes on with the next command of a picture's list.
;; In: A0 = the command's address; A6 = <BlockParameters>
.proc NextCommand
    move.w [a0]+,d0
    movea.l [DrawCommands,pc,d0.w],a1
    jmp [a1]
.endproc

;; The commands' routines, in <Draw>'s order.
DrawCommands:
    Long EndList
    Long DrawHorizontalLine
    Long DrawVerticalLine
    Long DrawBox
    Long DrawPatternedBox
    Long DrawBitmap
    Long DrawMixedBitmap
    Long DrawBitmapPart
    Long DrawCopyArea
    Long DrawDottedBox
    Long DrawDottedShape
    Long DrawPart
    Long ReturnFromPart
    Long DrawFilledShape
    Long DrawText

;; <EndPicture>: returns to <DrawPicture>'s caller.
.proc EndList
    rts
.endproc

;; <Part>: goes to another list. The place in this one waits on the stack.
.proc DrawPart
    move.l a0,-[a7]
    movea.l [a0],a0
    bra NextCommand
.endproc

;; <EndPart>: goes on after the <Part> command that this list was called by.
.proc ReturnFromPart
    movea.l [a7]+,a0
    addq.l #4,a0
    bra NextCommand
.endproc

;; <HorizontalLine>: a box with a height of 1.
.proc DrawHorizontalLine
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::WIDTH,a6]
    move.w [a0]+,[Blit::FIRST_COLOR,a6]
    move.l #SOLID_OPERATIONS,[Blit::OPERATIONS,a6]
    move.w #1,[Blit::HEIGHT,a6]
    clr.l [Blit::PATTERN,a6]
    bra.w DrawOnScreen
.endproc

;; <VerticalLine>: a box with a width of 1.
.proc DrawVerticalLine
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::HEIGHT,a6]
    move.w [a0]+,[Blit::FIRST_COLOR,a6]
    move.l #SOLID_OPERATIONS,[Blit::OPERATIONS,a6]
    move.w #1,[Blit::WIDTH,a6]
    clr.l [Blit::PATTERN,a6]
    bra.w DrawOnScreen
.endproc

;; <Box>. With the operations of a solid color, a plane is all zeros or all ones, and there is no source.
.proc DrawBox
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::HEIGHT,a6]
    move.w [a0]+,[Blit::WIDTH,a6]
    move.w [a0]+,[Blit::FIRST_COLOR,a6]
    move.l #SOLID_OPERATIONS,[Blit::OPERATIONS,a6]
    clr.l [Blit::PATTERN,a6]
    bra.w DrawOnScreen
.endproc

;; <PatternedBox>. The source is one word of ones that is read again and again, and the pattern masks it.
.proc DrawPatternedBox
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::HEIGHT,a6]
    move.w [a0]+,[Blit::WIDTH,a6]
    move.w [a0]+,[Blit::FIRST_COLOR,a6]
    move.w [a0]+,[Blit::SECOND_COLOR,a6]
    move.w [a0]+,[Blit::PATTERN_MASK,a6]
    move.l [a0]+,[Blit::PATTERN,a6]
    move.w #2,[Blit::PATTERN_LINE,a6]
    clr.w [Blit::PATTERN_PLANE,a6]
    move.l #TWO_COLOR_OPERATIONS,[Blit::OPERATIONS,a6]
    move.l #AllOnes,[Blit::SOURCE,a6]
    clr.w [Blit::SOURCE_PLANE,a6]
    clr.w [Blit::SOURCE_LINE,a6]
    clr.w [Blit::SOURCE_WORD,a6]
    clr.w [Blit::SOURCE_X,a6]
    clr.w [Blit::SOURCE_Y,a6]
    bra.w DrawOnScreen
.endproc

;; <Bitmap>.
.proc DrawBitmap
    clr.w [Blit::SOURCE_X,a6]
    clr.w [Blit::SOURCE_Y,a6]
    ; Falls into DrawFromBitmap.
.endproc

;; Draws a bitmap, from the place in it that is already in the block's parameters.
.proc DrawFromBitmap
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::HEIGHT,a6]
    move.w [a0]+,[Blit::WIDTH,a6]
    move.w [a0]+,[Blit::FIRST_COLOR,a6]
    move.w [a0]+,[Blit::SECOND_COLOR,a6]
    move.w [a0]+,[Blit::SOURCE_LINE,a6]
    move.l [a0]+,[Blit::SOURCE,a6]
    move.w #2,[Blit::SOURCE_WORD,a6]
    clr.w [Blit::SOURCE_PLANE,a6]
    move.l #TWO_COLOR_OPERATIONS,[Blit::OPERATIONS,a6]
    clr.l [Blit::PATTERN,a6]
    bra.w DrawOnScreen
.endproc

;; <MixedBitmap>.
.proc DrawMixedBitmap
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::HEIGHT,a6]
    move.w [a0]+,[Blit::WIDTH,a6]
    move.w [a0]+,[Blit::FIRST_COLOR,a6]
    move.w [a0]+,[Blit::SECOND_COLOR,a6]
    move.w [a0]+,[Blit::SOURCE_LINE,a6]
    move.l [a0]+,[Blit::SOURCE,a6]
    move.l [a0]+,[Blit::OPERATIONS,a6]
    move.w #2,[Blit::SOURCE_WORD,a6]
    clr.w [Blit::SOURCE_PLANE,a6]
    clr.w [Blit::SOURCE_X,a6]
    clr.w [Blit::SOURCE_Y,a6]
    clr.l [Blit::PATTERN,a6]
    bra.w DrawOnScreen
.endproc

;; Draws a part of a bitmap, which no picture has.
.proc DrawBitmapPart
    move.w [a0]+,[Blit::SOURCE_X,a6]
    move.w [a0]+,[Blit::SOURCE_Y,a6]
    bra.w DrawFromBitmap
.endproc

;; <CopyArea>. The source is the screen itself, with all of its planes.
.proc DrawCopyArea
    move.w [a0]+,[Blit::SOURCE_X,a6]
    move.w [a0]+,[Blit::SOURCE_Y,a6]
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::HEIGHT,a6]
    move.w [a0]+,[Blit::WIDTH,a6]
    clr.w [Blit::FIRST_COLOR,a6]
    clr.w [Blit::SECOND_COLOR,a6]
    move.l #COPY_OPERATIONS,[Blit::OPERATIONS,a6]
    clr.l [Blit::PATTERN,a6]
    move.l [DrawnScreen],[Blit::SOURCE,a6]
    move.w [Planes],d0
    move.w d0,[Blit::PLANES,a6]
    add.w d0,d0
    move.w d0,[Blit::SOURCE_WORD,a6]
    move.w [LineBytes],[Blit::SOURCE_LINE,a6]
    move.w #2,[Blit::SOURCE_PLANE,a6]
    bra.w DrawOnScreen
.endproc

;; <DottedBox>.
.proc DrawDottedBox
    move.l #DOTTED_OPERATIONS,[Blit::OPERATIONS,a6]
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::HEIGHT,a6]
    move.w [a0]+,[Blit::WIDTH,a6]
    move.w [a0]+,[Blit::FIRST_COLOR,a6]
    move.w [a0]+,[Blit::PATTERN_MASK,a6]
    move.l [a0]+,[Blit::PATTERN,a6]
    clr.w [Blit::SECOND_COLOR,a6]
    move.w #2,[Blit::PATTERN_LINE,a6]
    clr.w [Blit::PATTERN_PLANE,a6]
    move.l #AllOnes,[Blit::SOURCE,a6]
    clr.w [Blit::SOURCE_PLANE,a6]
    clr.w [Blit::SOURCE_LINE,a6]
    clr.w [Blit::SOURCE_WORD,a6]
    clr.w [Blit::SOURCE_X,a6]
    clr.w [Blit::SOURCE_Y,a6]
    bra DrawOnScreen
.endproc

;; <DottedShape>.
.proc DrawDottedShape
    move.l #DOTTED_OPERATIONS,[Blit::OPERATIONS,a6]
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::HEIGHT,a6]
    move.w [a0]+,[Blit::WIDTH,a6]
    move.w [a0]+,[Blit::FIRST_COLOR,a6]
    move.w [a0]+,[Blit::SOURCE_LINE,a6]
    move.w [a0]+,[Blit::PATTERN_MASK,a6]
    move.l [a0]+,[Blit::PATTERN,a6]
    move.l [a0]+,[Blit::SOURCE,a6]
    clr.w [Blit::SECOND_COLOR,a6]
    move.w #2,[Blit::PATTERN_LINE,a6]
    clr.w [Blit::PATTERN_PLANE,a6]
    clr.w [Blit::SOURCE_PLANE,a6]
    move.w #2,[Blit::SOURCE_WORD,a6]
    clr.w [Blit::SOURCE_X,a6]
    clr.w [Blit::SOURCE_Y,a6]
    ; Falls into DrawOnScreen.
.endproc

;; Copies the block to <DrawnScreen>, and goes on with the list.
;; In: A0 = the next command's address; A6 = <BlockParameters>, but for the target
.proc DrawOnScreen
    move.l [DrawnScreen],[Blit::TARGET,a6]
    move.w [Planes],d0
    move.w d0,[Blit::PLANES,a6]
    add.w d0,d0
    move.w d0,[Blit::TARGET_WORD,a6]
    move.w [LineBytes],[Blit::TARGET_LINE,a6]
    move.w #2,[Blit::TARGET_PLANE,a6]
    movem.l a0/a6,-[a7]
    bsr.w CopyBlock
    movem.l [a7]+,a0/a6
    bra.w NextCommand
.endproc

;; A line of ones, the source of a box.
AllOnes:
    .dbyt $FFFF

;; <FillShape>: draws the pieces of an outline, one line of ones after the other, in memory with one plane.
.proc DrawFilledShape
    move.l #ONES_OPERATIONS,[Blit::OPERATIONS,a6]
    move.w #2,[Blit::TARGET_WORD,a6]
    move.w #1,[Blit::HEIGHT,a6]
    clr.w [Blit::TARGET_PLANE,a6]
    clr.l [Blit::PATTERN,a6]
    clr.w [Blit::TARGET_Y,a6]
    move.w [a0]+,[Blit::TARGET_LINE,a6]
    movea.l [a0]+,a5
    move.l [a0]+,[Blit::TARGET,a6]
    NextPiece:
    move.w #1,[Blit::PLANES,a6]

    ; The columns before the piece. A negative number leaves the piece on the line that is due: the first of all, or
    ; the one before's.
    clr.w d0
    move.w [Blit::TARGET_Y,a6],d1
    move.b [a5]+,d0
    bge HasColumn
    neg.b d0
    subq.w #1,d1
    HasColumn:
    move.w d0,[Blit::TARGET_X,a6]
    addq.w #1,d1
    move.w d1,[Blit::TARGET_Y,a6]
    move.b [a5]+,d0
    beq.w NextCommand
    move.w d0,[Blit::WIDTH,a6]
    movem.l a0/a6,-[a7]
    bsr.w CopyBlock
    movem.l [a7]+,a0/a6
    bra NextPiece
.endproc

;; <Text>: draws the letters of a text, each as a bitmap out of the font, whose line has all letters side by side.
.proc DrawText
    move.l #TWO_COLOR_OPERATIONS,[Blit::OPERATIONS,a6]
    move.l [Font],[Blit::SOURCE,a6]
    move.w [FontLines],[Blit::HEIGHT,a6]
    move.w [FontLineBytes],[Blit::SOURCE_LINE,a6]
    move.w #LETTER_WIDTH,[Blit::WIDTH,a6]
    move.w #2,[Blit::SOURCE_WORD,a6]
    clr.w [Blit::SOURCE_PLANE,a6]
    clr.w [Blit::SOURCE_Y,a6]
    move.l [DrawnScreen],[Blit::TARGET,a6]
    move.w [LineBytes],[Blit::TARGET_LINE,a6]
    move.w #2,[Blit::TARGET_PLANE,a6]
    move.w [Planes],d0
    add.w d0,d0
    move.w d0,[Blit::TARGET_WORD,a6]

    ; The command's words. The text's address is kept in A5.
    move.w [a0]+,[Blit::TARGET_X,a6]
    move.w [a0]+,[Blit::TARGET_Y,a6]
    move.w [a0]+,d6
    move.w [a0]+,d7
    movea.l [a0]+,a5
    NextLetter:
    clr.w d0
    move.b [a5]+,d0
    beq.w NextCommand
    bgt IsLetter

    ; A negative code moves to the right.
    neg.b d0
    add.w d0,[Blit::TARGET_X,a6]
    bra NextLetter
    IsLetter:
    subq.w #1,d0
    asl.w #LETTER_SHIFT,d0
    move.w d0,[Blit::SOURCE_X,a6]
    move.w [Planes],d0
    move.w d0,[Blit::PLANES,a6]
    move.w d6,[Blit::SECOND_COLOR,a6]
    move.w d7,[Blit::FIRST_COLOR,a6]
    movem.l d6-d7/a0/a5-a6,-[a7]
    bsr.w CopyBlock
    movem.l [a7]+,d6-d7/a0/a5-a6
    addq.w #LETTER_WIDTH,[Blit::TARGET_X,a6]
    bra NextLetter
.endproc

    ; A nop, to begin the next routine at a multiple of four.
    .dbyt $4E71
