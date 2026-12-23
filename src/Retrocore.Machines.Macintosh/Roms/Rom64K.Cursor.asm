; retrocore: style=strict
;; Macintosh 64K ROM: the cursor ($400D38-$401017)
;;
;; The cursor's drawing, which QuickDraw's traps go to through the routines at <CursorRoutines>, and its following the
;; mouse, which the vertical blanking's handler does with <MoveCursor>. The cursor is 16 pixels square and is put over
;; the screen's own bits, which are kept to put back; it is off the screen while anything draws where it is.

;; The lines of a cursor, and its columns.
CURSOR_SIZE = 16

;; The bytes in the lines of a cursor's image or its mask.
CURSOR_IMAGE_BYTES = 32

;; The bytes that <SetCursorImage> takes on the stack.
CURSOR_IMAGE_PARAMETERS = 14

;; The screen's lines.
SCREEN_HEIGHT = 342

;; The screen's columns.
SCREEN_WIDTH = 512

;; Entries in <CursorVectors>.
;; Parameters:
;;   name = the routine
.macro CursorVector name
    .dbyt name - CursorVectors
.endmacro

;; Where <CursorRoutines> are, as <SetVectors> takes them.
CursorVectors:
    CursorVector HideCursor
    CursorVector ShowCursor
    CursorVector ShieldCursor
    CursorVector GetScreenAddress
    CursorVector GetScreenSize
    CursorVector InitCursor
    CursorVector SetCursorImage
    CursorVector ObscureCursor

;; Hides the cursor until the mouse moves, if it isn't so already. Goes on into <HideCursor>.
;; Keeps: d0-d7, a0-a7
.proc ObscureCursor
    ; <MoveCursor> leaves the cursor alone while <CursorBusy> is set.
    move.b #1,[CursorBusy].w
    bset #0,[CursorObscured].w
    bne HideCursor::Done
.endproc

;; Hides the cursor until <ShowCursor> has been called as often.
;; Keeps: d0-d7, a0-a7
.proc HideCursor
    move.b #1,[CursorBusy].w
    tst.b [CursorDrawn].w
    beq Hidden

    ; Puts back what was under it, a long in each of its lines, and empties its rectangle.
    movem.l d0-d1/a0-a1,-[a7]
    lea [CursorRect].w,a1
    move.w [a1],d1
    clr.l [a1]+
    sub.w [a1],d1
    clr.l [a1]
    neg.w d1
    movea.l [CursorAddress].w,a1
    lea [CursorSaved].w,a0
    moveq #SCREEN_ROW_BYTES,d0
    NextLine:
    move.l [a0]+,[a1]
    adda.w d0,a1
    subq.w #1,d1
    bne NextLine
    clr.b [CursorDrawn].w
    movem.l [a7]+,d0-d1/a0-a1
    Hidden:
    subq.w #1,[CursorLevel].w
    Done:
    clr.b [CursorBusy].w
    rts
.endproc

;; Shows the cursor, whatever had hidden it. Goes on into <ShowCursor>.
;; Keeps: d0-d7, a0-a7
.proc InitCursor
    move.b #1,[CursorBusy].w
    clr.b [CursorObscured].w
    clr.w [CursorLevel].w
.endproc

;; Undoes a <HideCursor>, and shows the cursor when that was the last one.
;; Keeps: d0-d7, a0-a7
.proc ShowCursor
    move.b #1,[CursorBusy].w
    addq.w #1,[CursorLevel].w
    blt HideCursor::Done
    clr.w [CursorLevel].w
    tst.b [CursorDrawn].w
    bne HideCursor::Done
    movem.l d0-d5/a0-a3,-[a7]
    moveq #CURSOR_SIZE,d5
    lea [CursorSaved].w,a0
    lea [CursorImage].w,a2
    lea [CursorMask].w,a3

    ; D0 is where the image starts across: the mouse, less the place in the image that points. The image goes in a long
    ; that starts at a word, D2 is how far to turn it left for that, and D3 is a mask of its 16 columns: its low word is
    ; all ones before the shift, and the high one 0.
    move.w [MousePosition + 2].w,d0
    sub.w [CursorHotSpot + 2].w,d0
    moveq #CURSOR_SIZE - 1,d2
    and.w d0,d2
    neg.w d2
    add.w d5,d2
    moveq #0,d3
    subq.w #1,d3
    lsl.l d2,d3
    andi.w #~(CURSOR_SIZE - 1),d0
    bge LeftDone

    ; It starts to the left of the screen: the long is the screen's first, with only what is right of the edge.
    moveq #0,d0
    swap d3
    sub.w d3,d3
    add.w d5,d2
    LeftDone:
    cmpi.w #SCREEN_WIDTH - 32,d0
    ble RightDone

    ; It goes past the right edge: the long is the line's last, with only what is left of the edge.
    move.w #SCREEN_WIDTH - 32,d0
    sub.w d3,d3
    swap d3
    add.w d5,d2

    ; D1 is the image's first line on the screen, and D4 how many show.
    RightDone:
    move.w d5,d4
    move.w [MousePosition].w,d1
    sub.w [CursorHotSpot].w,d1
    bge TopDone
    add.w d1,d4
    add.w d1,d1

    ; Two bytes of the image and the mask for each line above the screen.
    suba.w d1,a2
    suba.w d1,a3
    moveq #0,d1
    TopDone:
    cmpi.w #SCREEN_HEIGHT - CURSOR_SIZE,d1
    ble BottomDone
    move.w #SCREEN_HEIGHT,d4
    sub.w d1,d4

    ; Its rectangle, 32 columns wide.
    BottomDone:
    lea [CursorRect].w,a1
    move.w d1,[a1]+
    move.w d0,[a1]+
    move.w d1,[a1]
    add.w d4,[a1]+
    move.w d0,[a1]
    addi.w #32,[a1]

    ; The screen's address of its first long.
    movea.l [ScrnBase].w,a1
    lsr.w #3,d0
    adda.w d0,a1
    moveq #SCREEN_ROW_BYTES,d5
    mulu d5,d1
    adda.l d1,a1
    move.l a1,[CursorAddress].w
    bra CountLine

    ; Keeps the screen's long, clears the mask's bits in it and inverts the image's.
    NextLine:
    move.w [a2]+,d0
    rol.l d2,d0
    and.l d3,d0
    move.w [a3]+,d1
    rol.l d2,d1
    and.l d3,d1
    not.l d1
    move.l [a1],[a0]+
    and.l d1,[a1]
    eor.l d0,[a1]
    adda.w d5,a1
    CountLine:
    dbf d4,NextLine
    move.b #1,[CursorDrawn].w
    movem.l [a7]+,d0-d5/a0-a3
    clr.b [CursorBusy].w
    rts
.endproc

;; Hides the cursor if any of it is in a rectangle or just under it, and otherwise only counts as a <HideCursor>.
;; In: 4(a7) = the rectangle's bottom, 6(a7) = its right, 8(a7) = its top, 10(a7) = its left, words
;; Out: a7 = after the rectangle
;; Keeps: d0-d7, a0-a6
.proc ShieldCursor
    movem.l d0/a0,-[a7]
    lea [CursorRect].w,a0
    move.w [2 * 4 + 4,a7],d0
    cmp.w [a0]+,d0
    blt NotInside
    cmpi.w #SCREEN_WIDTH - 16,[a0] ; no cursor starts this far right
    bge Hide
    move.w [2 * 4 + 6,a7],d0
    cmp.w [a0]+,d0
    ble NotInside
    move.w [2 * 4 + 8,a7],d0
    cmp.w [a0]+,d0
    bge NotInside
    move.w [2 * 4 + 10,a7],d0
    cmp.w [a0],d0
    bge NotInside
    Hide:
    bsr.w HideCursor
    bra Done
    NotInside:
    subq.w #1,[CursorLevel].w

    ; Takes the rectangle off from under the return address.
    Done:
    movem.l [a7]+,d0/a0
    move.l [a7]+,[a7]
    move.l [a7]+,[a7]
    rts
.endproc

;; Sets the cursor's image and mask, and draws the cursor again if they are others.
;;
;; The mask has to follow the image at once, and both have 16 lines: the parameters that say otherwise aren't looked at.
;; In: 4(a7) = the mask's address, which isn't used, 8(a7) = the image's address, 12(a7) = how many lines both have, a
;; word, which isn't used, 14(a7) = the point of the image that is at the mouse, down and across
;; Out: a7 = after the four
;; Keeps: d3-d7, a2-a6
.proc SetCursorImage
    movea.l [8,a7],a0
    lea [CursorImage].w,a1
    moveq #CURSOR_IMAGE_BYTES * 2 / 4 - 1,d2

    ; Copies both, and counts the longs that change. The mask follows the image.
    moveq #0,d1
    NextLong:
    move.l [a0]+,d0
    cmp.l [a1],d0
    beq SameLong
    addq.w #1,d1
    SameLong:
    move.l d0,[a1]+
    dbf d2,NextLong

    ; The point goes in as it is, even one that isn't in the cursor.
    move.l [$000E,a7],[CursorHotSpot].w
    tst.w d1
    beq Done
    bsr.w HideCursor
    bsr.w ShowCursor
    Done:
    movea.l [a7]+,a0
    adda.w #CURSOR_IMAGE_PARAMETERS,a7
    jmp [a0]
.endproc

;; Gets the screen's address.
;; Out: (a7) = the screen's first byte, a long that the caller has made room for
;; Keeps: d0-d7, a0-a7
.proc GetScreenAddress
    move.l [ScrnBase].w,[4,a7]
    rts
.endproc

;; Gets the screen's size.
;; In: 4(a7) = where to write its lines, 8(a7) = where to write its columns
;; Out: a7 = after the two
;; Keeps: d0-d7, a2-a6
.proc GetScreenSize
    movea.l [a7]+,a1
    movea.l [a7]+,a0
    move.w #SCREEN_HEIGHT,[a0]
    movea.l [a7]+,a0
    move.w #SCREEN_WIDTH,[a0]
    jmp [a1]
.endproc

;; The SCC's status handler for the mouse's movement across, on channel A: a line of the mouse's changed, and whether
;; its other line, on the VIA, is the same tells the direction.
;; In: d0 = the channel's status, whose bit 3 is the line
.proc MouseMovedAcross
    move.b [ViaBase + Via::BUFFER_B],d1

    ; Puts the line where the other is.
    add.w d0,d0
    eor.w d0,d1
    btst #PortB::MOUSE_X2_BIT,d1
    beq Left
    addq.w #1,[MouseMoved + 2].w
    move.b [CursorFollows].w,[CursorMoved].w
    rts
    Left:
    subq.w #1,[MouseMoved + 2].w
    move.b [CursorFollows].w,[CursorMoved].w
    rts
.endproc

;; The SCC's status handler for the mouse's movement down and up, on channel B, as <MouseMovedAcross> is for the other
;; direction.
;; In: d0 = the channel's status, whose bit 3 is the line
.proc MouseMovedDown
    move.b [ViaBase + Via::BUFFER_B],d1
    add.w d0,d0
    add.w d0,d0
    eor.w d0,d1
    btst #PortB::MOUSE_Y2_BIT,d1
    beq Down
    subq.w #1,[MouseMoved].w
    move.b [CursorFollows].w,[CursorMoved].w
    rts
    Down:
    addq.w #1,[MouseMoved].w
    move.b [CursorFollows].w,[CursorMoved].w
    Return:
    rts
.endproc

;; Moves the cursor to the mouse, for <CursorTask>. When the mouse has gone far since the last time, doubles that.
;; Keeps: d3-d7, a1-a7
.proc MoveCursor
    tst.b [CursorMoved].w
    beq MouseMovedDown::Return
    tst.b [CursorBusy].w
    bne MouseMovedDown::Return
    tst.b [CursorFollows].w
    beq Draw

    ; How far, down in D0 and across in D1, and both together in D2.
    move.w [MouseMoved].w,d0
    sub.w [MouseRaw].w,d0
    move.w d0,d2
    bge DownFound
    neg.w d2
    DownFound:
    move.w [MouseMoved + 2].w,d1
    sub.w [MouseRaw + 2].w,d1
    bge Right
    sub.w d1,d2
    bra AcrossFound
    Right:
    add.w d1,d2
    AcrossFound:
    tst.b [MouseScaling].w
    beq Scaled
    cmp.w [CrsrThresh].w,d2
    blt Scaled
    add.w d1,d1
    add.w d0,d0
    Scaled:
    add.w d1,[MouseRaw + 2].w
    add.w d0,[MouseRaw].w
    lea [CursorLimits].w,a0
    move.l [MouseRaw].w,d0
    bsr PinPoint
    move.l d0,[MouseRaw].w
    move.l d0,[MouseMoved].w

    ; The position, on the grid.
    and.l [MouseGrid].w,d0
    move.l [MouseOffset].w,d1
    beq OffsetDone
    add.l d1,d0
    bsr PinPoint
    OffsetDone:
    move.l d0,[MousePosition].w

    ; An obscured cursor is hidden already.
    Draw:
    tst.b [CursorObscured].w
    bne IsHidden
    bsr.w HideCursor
    IsHidden:
    clr.b [CursorMoved].w
    clr.b [CursorObscured].w
    bsr.w ShowCursor
    rts
.endproc

;; Moves a point into a rectangle. One that is just on the right or the bottom edge stays there.
;; In: d0 = the point, down and across, a0 = the rectangle
;; Out: d0 = the point
;; Keeps: d1-d7, a0-a7
.proc PinPoint
    cmp.w [2,a0],d0
    bge LeftDone
    move.w [2,a0],d0
    LeftDone:
    cmp.w [6,a0],d0
    ble AcrossDone
    move.w [6,a0],d0
    subq.w #1,d0
    AcrossDone:
    swap d0
    cmp.w [a0],d0
    bge TopDone
    move.w [a0],d0
    TopDone:
    cmp.w [4,a0],d0
    ble DownDone
    move.w [4,a0],d0
    subq.w #1,d0
    DownDone:
    swap d0
    rts
.endproc

;; Moves a point into a rectangle: the PinRect trap.
;; In: 4(a7) = the point, 8(a7) = the rectangle's address
;; Out: a7 = after the two, (a7) = the point
;; Keeps: d1-d7, a1-a6
.proc PinRect
    move.l [4,a7],d0
    movea.l [8,a7],a0
    bsr PinPoint
    movea.l [a7]+,a0
    addq.w #8,a7
    move.l d0,[a7]
    jmp [a0]
.endproc
