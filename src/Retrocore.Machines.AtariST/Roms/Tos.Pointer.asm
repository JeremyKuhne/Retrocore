; retrocore: style=strict
;; TOS: THE MOUSE POINTER
;;
;; Follows the mouse, and draws its pointer on the screen, whose pixels under it are saved. The pointer is drawn while
;; the picture isn't shown: the mouse's packets only leave its new place, and the vertical blanking's routine
;; <DrawPointerAtBlanking> moves it. Tos.asm describes the system as a whole.

;; Takes a packet of the mouse from the keyboard: the routine at <MouseRoutine>. It keeps the buttons and the place, and
;; calls <UserButton> for a change of the buttons, and <UserMotion> and <UserPointer> for a movement.
;; In: a0 = the packet: a byte of $F8 to $FB, whose bits 0 and 1 are the right and the left button, and the movements
;;   across and down, bytes
.proc FollowMouse
    .if TOS_VERSION < $104
    tst.b [PointerIsBusy]
    bne.w Ignore
    .endif
    ; D0: the buttons, and then the column. D1: the line.
    movem.l d0-d7/a0-a6,-[a7]
    move.b [a0],d0
    move.b d0,d1
    .if TOS_VERSION < $104
    andi.b #$F8,d1
    cmpi.b #$F8,d1
    .else
    and.b #$F8,d1
    cmp.b #$F8,d1
    .endif
    bne.w Return

    ; The buttons change places: bit 0 is the left one's from here on.
    .if TOS_VERSION < $104
    andi.w #3,d0
    .else
    and.w #3,d0
    .endif
    lsr.b #1,d0
    bcc TestButtons
    bset #1,d0
    TestButtons:
    move.b [MouseState],d1
    .if TOS_VERSION < $104
    andi.w #3,d1
    .else
    and.w #3,d1
    .endif
    cmp.b d1,d0
    beq TestMotion

    ; <UserButton> gets the new buttons in D0, and may change them.
    move.w d1,-[a7]
    movea.l [UserButton],a1
    jsr [a1]
    move.w [a7]+,d1
    move.w d0,[PointerButtons]

    ; Bits 6 and 7 of <MouseState> tell which button has changed.
    eor.b d0,d1
    ror.b #2,d1
    or.b d1,d0
    move.b d0,[MouseState]
    TestMotion:
    move.b [1,a0],d0
    or.b [2,a0],d0
    bne Move
    bclr #MOUSE_MOVED,[MouseState]
    bra Return
    Move:
    bset #MOUSE_MOVED,[MouseState]
    .if TOS_VERSION < $104
    move.w [PointerX],d0
    move.b [1,a0],d1
    ext.w d1
    add.w d1,d0
    move.w [PointerY],d1
    .else
    move.l [PointerX],d0
    move.l d0,d1
    swap d0
    move.b [1,a0],d3
    ext.w d3
    add.w d3,d0
    .endif
    move.b [2,a0],d3
    ext.w d3
    add.w d3,d1

    ; <UserMotion> gets the new place, and may change it.
    bsr KeepOnScreen
    movea.l [UserMotion],a1
    jsr [a1]
    bsr KeepOnScreen
    .if TOS_VERSION < $104
    move.w d0,[PointerX]
    move.w d1,[PointerY]
    .else
    lea [PointerX],a1
    move.w d0,[a1]+
    move.w d1,[a1]
    .endif
    movea.l [UserPointer],a1
    jsr [a1]
    Return:
    movem.l [a7]+,d0-d7/a0-a6
    Ignore:
    rts
.endproc

;; Limits a place to the screen.
;; In: d0 = the column; d1 = the line
;; Out: d0, d1 = the same, or the nearest on the screen
.proc KeepOnScreen
    tst.w d0
    bge TestRight
    clr.w d0
    bra TestTop
    TestRight:
    cmp.w [DeviceTable],d0
    ble TestTop
    UseLastColumn:
    move.w [DeviceTable],d0
    TestTop:
    tst.w d1
    bge TestBottom
    clr.w d1
    rts
    TestBottom:
    cmp.w [LastLine],d1
    ble Return
    UseLastLine:
    move.w [LastLine],d1
    Return:
    rts

.endproc

;; What <UserPointer> is at the start: has the next vertical blanking draw the pointer in its new place.
;; In: d0 = the column; d1 = the line
;; Uses: a0
.proc AskForPointer
    .if TOS_VERSION < $104
    tst.w [PointerHides]
    bne Return
    .endif
    move sr,-[a7]
    ori #HIGHEST_LEVEL,sr
    lea [NewPointerX],a0
    move.w d0,[a0]+
    move.w d1,[a0]+
    bset #0,[a0]
    move [a7]+,sr
    Return:
    rts
.endproc

;; Draws the pointer in its new place, if it has moved and is shown. The first routine in the list of the vertical
;; blanking's.
;; Uses: d0-d7, a0-a6
.proc DrawPointerAtBlanking
    .if TOS_VERSION < $102
    move sr,-[a7]
    ori #HIGHEST_LEVEL,sr
    bclr #0,[PointerMoved]
    beq RestoreInterrupts
    lea [NewPointerX],a0
    move.w [a0]+,d0
    move.w [a0]+,d1
    move [a7]+,sr
    .endif
    .if TOS_VERSION >= $104
    tst.w [PointerHides]
    bne Return
    .endif
    tst.b [PointerIsBusy]
    .if TOS_VERSION < $102
    bne Done
    .else
    bne Return
    .endif
    .if TOS_VERSION >= $102
    bclr #0,[PointerMoved]
    beq Return
    move.l [NewPointerX],d1
    move.l d1,d0
    swap d0
    .endif
    movem.w d0-d1,-[a7]
    lea [PointerSaveLines],a2
    bsr.w UndrawPointer
    movem.w [a7]+,d0-d1
    lea [PointerHotX],a0
    lea [PointerSaveLines],a2
    bsr DrawPointer
    .if TOS_VERSION < $102
    Done:
    rts
    RestoreInterrupts:
    move [a7]+,sr
    .endif
    Return:
    rts
.endproc

;; The VDI's function 125, `vex_butv`: sets <UserButton>, and answers with the address that it had. The routine gets the
;; buttons in D0.
;; Uses: a0
.proc ExchangeButtonRoutine
    movea.l [CallControl],a0
    move.l [UserButton],[ControlArray::SECOND,a0]
    move.l [ControlArray::FIRST,a0],[UserButton]
    rts
.endproc

;; The VDI's function 126, `vex_motv`: sets <UserMotion>, and answers with the address that it had. The routine gets the
;; place in D0 and D1.
;; Uses: a0
.proc ExchangeMotionRoutine
    movea.l [CallControl],a0
    move.l [UserMotion],[ControlArray::SECOND,a0]
    move.l [ControlArray::FIRST,a0],[UserMotion]
    rts
.endproc

;; The VDI's function 127, `vex_curv`: sets <UserPointer>, and answers with the address that it had. The routine gets
;; the place in D0 and D1.
;; Uses: a0
.proc ExchangePointerRoutine
    movea.l [CallControl],a0
    move.l [UserPointer],[ControlArray::SECOND,a0]
    move.l [ControlArray::FIRST,a0],[UserPointer]
    rts
.endproc

;; The line-A routine 13: draws a form of 16 by 16 pixels, the pointer or a program's own, and saves what is under it.
;; In: a0 = the form: words with the column and the line of its hot spot, with 1 or -1 as <PointerMode> has it, with the
;;   mask's and the form's color, and then <PointerForm>; a2 = the room for what is saved, as from <PointerSaveLines>
;;   on: 8 bytes and up to 64 for each plane; d0 = the hot spot's column on the screen; d1 = its line
;; Uses: d0-d7, a0-a6
.proc DrawPointer
    ; A3: the routine that moves a line of the form to its place. A4: the one that puts it into the screen's pixels. A5:
    ; the one that writes them. A6: the end of the loop for the lines. D5: the lines. D6: the pixels that the form moves
    ; by.
    move.w [PointerBackColor - PointerHotX,a0],-[a7]
    move.w [PointerFrontColor - PointerHotX,a0],-[a7]
    clr.w d2
    tst.w [PointerMode - PointerHotX,a0]
    bge SetRules
    moveq #16,d2
    SetRules:
    move.w d2,-[a7]
    clr.w d2

    ; The form's first column. A form that begins left of the screen has only its second word drawn, one that ends right
    ; of it only its first, and one between them both, a long.
    bclr #POINTER_IS_WIDE,[PointerSaveState - PointerSaveLines,a2]
    sub.w [0,a0],d0
    bcs IsAtLeft
    move.w [DeviceTable],d3
    sub.w #15,d3
    cmp.w d3,d0
    bhi IsAtRight
    bset #POINTER_IS_WIDE,[PointerSaveState - PointerSaveLines,a2]
    bra PlaceLines
    IsAtLeft:
    add.w #16,d0
    moveq #8,d2
    bra PlaceLines
    IsAtRight:
    moveq #16,d2

    ; Its first line, and the lines that are on the screen.
    PlaceLines:
    sub.w [PointerHotY - PointerHotX,a0],d1
    lea [PointerForm - PointerHotX,a0],a0
    bcs IsAbove
    move.w [LastLine],d3
    sub.w #15,d3
    cmp.w d3,d1
    bhi IsAtBottom
    moveq #16,d5
    bra GetPlace
    IsAbove:
    move.w d1,d5
    add.w #16,d5
    asl.w #2,d1
    suba.w d1,a0
    clr.w d1
    bra GetPlace
    IsAtBottom:
    move.w [LastLine],d5
    sub.w d1,d5
    addq.w #1,d5
    GetPlace:
    bsr.w GetPixelPlace
    movea.l [_v_bas_ad],a1
    .if TOS_VERSION >= $104
    adda.l d1,a1
    .endif

    ; The form moves by at most 8 pixels: to the right in the first word of two, or to the left from the second.
    .if TOS_VERSION < $104
    adda.w d1,a1
    .endif
    lea [MoveLineRight],a3
    move.w d0,d6
    cmp.w #8,d6
    bcs GetRoutines
    lea [MoveLineLeft],a3
    move.w #16,d6
    sub.w d0,d6
    GetRoutines:
    movea.l [PointerWriters,pc,d2.w],a5
    movea.l [PointerWriters + 4,pc,d2.w],a6
    move.w [ScreenPlanes],d2
    move.w d2,d3
    add.w d3,d3
    move.w [FormBytes],d4
    move.l a1,[PointerSavePlace - PointerSaveLines,a2]
    move.w d5,[0,a2]
    bset #POINTER_IS_SAVED,[PointerSaveState - PointerSaveLines,a2]
    lea [PointerSave - PointerSaveLines,a2],a2
    move.l a1,d7
    move.w d5,d1
    bra DrawPointerPlanes::Count
.endproc

;; For a form on two words, on the second of them and on the first: the routine that writes a line, and the end of its
;; loop.
PointerWriters:
    Long DrawWideLine::Write
    Long DrawWideLine::Count
    Long DrawSecondWord::Write
    Long DrawSecondWord::Count
    Long DrawFirstWord::Write
    Long DrawFirstWord::Count

;; Draws the pointer in each plane. It starts at `DrawPointerPlanes::Count`.
;; In: a0 = the form's first line to draw; a1 = its place on the screen; a2 = the room for what is saved; a3 = the
;;   routine that moves a line; a5, a6 = the entries of <PointerWriters>; a7 = the stack, with the rules' offset, the
;;   form's color and the mask's, words that are taken away, and the return address; d1 = the lines; d2 = the planes; d3
;;   = the bytes from the first word to the second; d4 = the bytes from a line to the next; d5 = the lines; d6 = the
;;   pixels to move by; d7 = the same as A1
;; Uses: d0-d2, d5, d7, a0-a2, a4
.proc DrawPointerPlanes
    .enum Frame
        ROUTINES = 0
        FRONT = 2
        BACK = 4
    .endenum
    clr.w d0

    ; The plane's bits of the two colors choose the routine.
    lsr [Frame::FRONT,a7]
    addx.w d0,d0
    lsr [Frame::BACK,a7]
    roxl.w #3,d0
    add.w [Frame::ROUTINES,a7],d0
    movea.l [PointerRules,pc,d0.w],a4
    movem.l d1-d2,-[a7]
    jsr [a6]
    movem.l [a7]+,d1-d2
    move.w d1,d5
    lsl.w #2,d5
    suba.w d5,a0
    move.w d1,d5
    addq.l #2,d7
    movea.l d7,a1
    Count:
    dbf d2,DrawPointerPlanes
    addq.l #6,a7
    rts
.endproc

;; How the form is put into the screen's pixels: for the plane's bits of the form's color and the mask's 0 and 0, 0 and
;; 1, 1 and 0, and 1 and 1; and the same four for a pointer that inverts.
PointerRules:
    Long ClearBoth
    Long SetMaskClearForm
    Long ClearMaskSetForm
    Long SetBoth
    Long InvertFormClearMask
    Long SetMaskInvertForm
    Long ClearMaskInvertForm
    Long InvertMaskSetForm

;; Draws the form's lines on two words.
;; In: d5 = the lines; a0 = the form; a1 = the place on the screen; a2 = the room for what is saved; a3, a4, a5 = the
;;   routines that go on, the last to `DrawWideLine::Write`; d3 = the bytes to the second word; d4 = the bytes to the
;;   next line; d6 = what the first of them moves by
;; Uses: d0-d2, d5, a0-a2
.proc DrawWideLine
    move.w [a1],d2
    swap d2
    move.w [0,a1,d3.w],d2
    move.l d2,[a2]+
    jmp [a3]
    Write:
    move.w d2,[0,a1,d3.w]
    swap d2
    move.w d2,[a1]
    adda.w d4,a1
    Count:
    dbf d5,DrawWideLine
    rts
.endproc

;; <DrawWideLine> for a form that only has its second word on the screen. It takes what <DrawWideLine> does.
;; Uses: d0-d2, d5, a0-a2
.proc DrawSecondWord
    move.w [a1],d2
    move.w d2,[a2]+
    jmp [a3]
    Write:
    move.w d2,[a1]
    adda.w d4,a1
    Count:
    dbf d5,DrawSecondWord
    rts
.endproc

;; <DrawWideLine> for a form that only has its first word on the screen. It takes what <DrawWideLine> does.
;; Uses: d0-d2, d5, a0-a2
.proc DrawFirstWord
    move.w [a1],d2
    move.w d2,[a2]+
    swap d2
    jmp [a3]
    Write:
    swap d2
    move.w d2,[a1]
    adda.w d4,a1
    Count:
    dbf d5,DrawFirstWord
    rts
.endproc

;; Moves a line of the form and of its mask from the second word of two to the left.
;; In: a0 = the line; a4 = the routine that goes on; d6 = the pixels
;; Out: d0 = the mask; d1 = the form; a0 = the next line
.proc MoveLineLeft
    moveq #0,d0
    move.w [a0]+,d0
    rol.l d6,d0
    moveq #0,d1
    move.w [a0]+,d1
    rol.l d6,d1
    jmp [a4]
.endproc

;; Moves a line of the form and of its mask from the first word of two to the right.
;; In: a0 = the line; a4 = the routine that goes on; d6 = the pixels
;; Out: d0 = the mask; d1 = the form; a0 = the next line
.proc MoveLineRight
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

;; Clears the pixels of the mask and of the form.
;; In: d0 = the mask; d1 = the form; d2 = the pixels; a5 = the routine that goes on
;; Out: d2 = the pixels to write
;; Uses: d0, d1
.proc ClearBoth
    .if TOS_VERSION >= $104
    or.l d1,d0
    .endif
    not.l d0
    and.l d0,d2
    .if TOS_VERSION < $104
    not.l d1
    and.l d1,d2
    .endif
    jmp [a5]
.endproc

;; Sets the pixels of the mask, and then clears those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d1
.proc SetMaskClearForm
    or.l d0,d2
    not.l d1
    and.l d1,d2
    jmp [a5]
.endproc

;; Clears the pixels of the mask, and then sets those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0
.proc ClearMaskSetForm
    not.l d0
    and.l d0,d2
    or.l d1,d2
    jmp [a5]
.endproc

;; Sets the pixels of the mask and of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
.proc SetBoth
    or.l d0,d2
    or.l d1,d2
    jmp [a5]
.endproc

;; Inverts the pixels of the form, and then clears those of the mask; in TOS 1.00 it inverts those of the mask and
;; clears those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0, d1
.proc InvertFormClearMask
    .if TOS_VERSION < $102
    eor.l d0,d2
    not.l d1
    and.l d1,d2
    .else
    eor.l d1,d2
    not.l d0
    and.l d0,d2
    .endif
    jmp [a5]
.endproc

;; Sets the pixels of the mask, and then inverts those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
.proc SetMaskInvertForm
    or.l d0,d2
    eor.l d1,d2
    jmp [a5]
.endproc

;; Clears the pixels of the mask, and then inverts those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
;; Uses: d0
.proc ClearMaskInvertForm
    not.l d0
    and.l d0,d2
    eor.l d1,d2
    jmp [a5]
.endproc

;; Inverts the pixels of the mask, and then sets those of the form. It takes what <ClearBoth> does.
;; Out: d2 = the pixels to write
.proc InvertMaskSetForm
    eor.l d0,d2
    or.l d1,d2
    jmp [a5]
.endproc

;; The line-A routine 12: puts back what was saved from under a form, if anything is.
;; In: a2 = the room with it, as from <PointerSaveLines> on
;; Uses: d2-d5, a0-a5
.proc UndrawPointer
    ; D2: the lines less 1. D3: the bytes from a line to the next. D4: the bytes that a plane has in the room.
    bclr #POINTER_IS_SAVED,[PointerSaveState - PointerSaveLines,a2]
    beq.w Return
    move.w [0,a2],d4
    move.w d4,d2
    subq.w #1,d2
    move.w [FormBytes],d3
    movea.l [PointerSavePlace - PointerSaveLines,a2],a0
    lea [PointerSave - PointerSaveLines,a2],a1
    move.w [ScreenPlanes],d5
    subq.w #2,d5
    bhi HasFourPlanes
    beq HasTwoPlanes

    ; One plane, by words or longs.
    btst #POINTER_IS_WIDE,[PointerSaveState - PointerSaveLines,a2]
    bne NextWideLine
    NextLine:
    move.w [a1]+,[a0]
    adda.w d3,a0
    dbf d2,NextLine
    rts
    NextWideLine:
    move.l [a1]+,[a0]
    adda.w d3,a0
    dbf d2,NextWideLine
    rts
    HasTwoPlanes:
    movea.l a0,a5
    add.w d4,d4
    btst #POINTER_IS_WIDE,[PointerSaveState - PointerSaveLines,a2]
    bne IsWideOnTwo
    movea.l a1,a2
    adda.w d4,a2
    NextLineOfTwo:
    move.w [a1]+,[a0]+
    move.w [a2]+,[a0]
    adda.w d3,a5
    movea.l a5,a0
    dbf d2,NextLineOfTwo
    rts
    IsWideOnTwo:
    movea.l a1,a2
    adda.w d4,a2
    adda.w d4,a2
    NextWideLineOfTwo:
    move.w [a1]+,[a0]+
    move.w [a2]+,[a0]+
    move.w [a1]+,[a0]+
    move.w [a2]+,[a0]
    adda.w d3,a5
    movea.l a5,a0
    dbf d2,NextWideLineOfTwo
    rts
    HasFourPlanes:
    movea.l a0,a5
    add.w d4,d4
    btst #POINTER_IS_WIDE,[PointerSaveState - PointerSaveLines,a2]
    bne IsWideOnFour
    movea.l a1,a2
    adda.w d4,a2
    movea.l a2,a3
    adda.w d4,a3
    movea.l a3,a4
    adda.w d4,a4
    NextLineOfFour:
    move.w [a1]+,[a0]+
    move.w [a2]+,[a0]+
    move.w [a3]+,[a0]+
    move.w [a4]+,[a0]
    adda.w d3,a5
    movea.l a5,a0
    dbf d2,NextLineOfFour
    rts
    IsWideOnFour:
    add.w d4,d4
    movea.l a1,a2
    adda.w d4,a2
    movea.l a2,a3
    adda.w d4,a3
    movea.l a3,a4
    adda.w d4,a4
    NextWideLineOfFour:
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
    dbf d2,NextWideLineOfFour
    Return:
    rts
.endproc

;; The line-A routine 10: takes the pointer from the screen when it is hidden for the first time, and counts how often.
;; Uses: d2-d5, a0-a5
.proc HidePointer
    .if TOS_VERSION < $104
    addq.b #1,[PointerIsBusy]
    addq.w #1,[PointerHides]
    cmpi.w #1,[PointerHides]
    .else
    lea [PointerHides],a2
    addq.w #1,[a2]
    cmpi.w #1,[a2]
    .endif
    bne Return
    move.l a6,-[a7]
    lea [PointerSaveLines],a2
    bsr.w UndrawPointer
    movea.l [a7]+,a6
    .if TOS_VERSION < $104
    clr.b [PointerMoved]
    Return:
    subq.b #1,[PointerIsBusy]
    .else
    Return:
    .endif
    rts
.endproc

;; The line-A routine 9: takes back one <HidePointer>, and draws the pointer when that was the last.
;; Uses: d0-d7, a0-a5
.proc ShowPointer
    .if TOS_VERSION < $104
    addq.b #1,[PointerIsBusy]
    subq.w #1,[PointerHides]
    .else
    cmpi.w #1,[PointerHides]
    .endif
    bgt CountShow
    .if TOS_VERSION < $104
    bmi IsShown
    move.w [PointerX],d0
    move.w [PointerY],d1
    .else
    blt IsShown
    move sr,d0
    ori #HIGHEST_LEVEL,sr
    move.l [PointerX],d1
    clr.b [PointerMoved]
    move d0,sr
    move.l d1,d0
    swap d0
    .endif
    move.l a6,-[a7]
    lea [PointerHotX],a0
    lea [PointerSaveLines],a2
    bsr.w DrawPointer
    movea.l [a7]+,a6
    .if TOS_VERSION < $104
    clr.b [PointerMoved]
    .else
    CountShow:
    subq.w #1,[PointerHides]
    rts
    .endif
    IsShown:
    clr.w [PointerHides]
    .if TOS_VERSION < $104
    CountShow:
    subq.b #1,[PointerIsBusy]
    .endif
    rts
.endproc

;; The VDI's function 111, `vsc_form`, and the line-A routine 11: gives the pointer a form. From TOS 1.04 on the next
;; vertical blanking draws it, and before when the pointer next moves or is shown.
;; In: IntegerInput = the address of the form: words with the column and the line of the hot spot, with 1 or -1 as
;;   <PointerMode> has it, with the mask's and the form's color, and then 16 words of the mask and 16 of the form
;; Uses: d0, a0, a1
.proc SetPointerForm
    ; The vertical blanking doesn't draw the pointer in the meantime.
    addq.b #1,[PointerIsBusy]
    movea.l [IntegerInput],a0
    lea [PointerHotX],a1
    move.w [a0]+,d0
    and.w #LAST_PIXEL,d0
    move.w d0,[PointerHotX]
    move.w [a0]+,d0
    and.w #LAST_PIXEL,d0
    move.w d0,[PointerHotY]
    move.w [a0]+,[PointerMode]

    ; A color that the screen hasn't got becomes 1.
    move.w [a0]+,d0
    cmp.w [DeviceColors],d0
    bmi SetBackColor
    moveq #1,d0
    SetBackColor:
    movea.l #ColorNumbers,a1
    add.w d0,d0
    move.w [0,a1,d0.w],[PointerBackColor]
    move.w [a0]+,d0
    cmp.w [DeviceColors],d0
    bmi SetFrontColor
    moveq #1,d0
    SetFrontColor:
    add.w d0,d0
    move.w [0,a1,d0.w],[PointerFrontColor]

    ; The mask and the form are kept line by line.
    moveq #15,d0
    lea [PointerForm],a1
    NextLine:
    move.w [a0]+,[a1]+
    move.w [$1E,a0],[a1]+
    dbf d0,NextLine
    .if TOS_VERSION >= $104
    lea [NewPointerX],a0
    move sr,d0
    ori #HIGHEST_LEVEL,sr
    move.l [PointerX],[a0]+
    bset #0,[a0]
    move d0,sr
    .endif
    subq.b #1,[PointerIsBusy]
    rts
.endproc

.if TOS_VERSION >= $104
;; Puts the pointer to a place, for compiled code.
;; In: a7 = the stack, with the return address and the column and the line, words
;; Uses: d0, d1, a0
.proc SetPointerPlace
    .enum Frame
        PLACE = 4
    .endenum
    lea [NewPointerX],a0
    move.l [Frame::PLACE,a7],d1
    move sr,d0
    ori #HIGHEST_LEVEL,sr
    move.l d1,[PointerX]
    move.l d1,[a0]+
    bset #0,[a0]
    move d0,sr
    rts
.endproc

;; The VDI's function 124, `vq_mouse`: answers with the mouse's buttons and the pointer's place.
;; Uses: d0, a0, a1
.proc SampleMouse
    movea.l [IntegerOutput],a0
    movea.l [PointOutput],a1
    move sr,d0
    ori #HIGHEST_LEVEL,sr
    move.w [PointerButtons],[a0]
    move.l [PointerX],[a1]
    move d0,sr
    movea.l [CallControl],a0
    moveq #1,d0
    move.w d0,[ControlArray::OUTPUT_POINTS,a0]
    move.w d0,[ControlArray::OUTPUT_WORDS,a0]
    rts
.endproc
.endif
