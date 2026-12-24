; retrocore: style=strict
;; TOS 1.00: THE AES'S CALLS OF THE VDI
;;
;; How the AES of TOS 1.00 calls the VDI, and what it does with the screen and the mouse pointer through it. The VDI is
;; told at each call where <VdiArrays> has the arrays. Tos.AesVdi.asm has the routines of the later versions.

;; Gets the memory for what is under a menu or an alert: a quarter of the screen, with its lines rounded up to 8 words,
;; and 32 bytes. In the low resolution these are 9,632 bytes, and otherwise 8,032.
;; Out: MenuSave = its address; MenuSaveBytes = its size
;; Uses: d0-d2, a0-a2
.proc MakeMenuSave
    .enum Frame
        LOCALS = -6
        QUARTER = -2
    .endenum
    link a6,#Frame::LOCALS
    clr.w [a7]
    clr.w -[a7]
    clr.l -[a7]
    move.l #MenuSave,-[a7]
    CallGem SetForm
    adda.l #10,a7
    move.w [MenuSave + MemoryForm::LINE_WORDS],d0
    addq.w #7,d0
    ext.l d0
    divs #8,d0
    move.w [MenuSave + MemoryForm::HEIGHT],d1
    muls [ScreenPlaneCount],d1
    ext.l d1
    divs #4,d1
    muls d1,d0
    move.w d0,[Frame::QUARTER,a6]
    move.w [Frame::QUARTER,a6],d0
    asl.w #4,d0
    add.w #32,d0
    ext.l d0
    move.l d0,[MenuSaveBytes]
    move.l [MenuSaveBytes],[a7]
    CallGem CallMalloc
    move.l d0,[MenuSave]
    ReturnGem 0
.endproc

;; Gives back the memory for what is under a menu.
;; Uses: d0-d2, a0-a2
.proc FreeMenuSave
    link a6,#-4
    move.l [MenuSave],[a7]
    CallGem CallMfree
    ReturnGem 0
.endproc

;; Tells where the memory for what is under a menu is and how large it is.
;; In: a7 = the stack, with the return address and the addresses for two longs
;; Uses: a0
.proc GetMenuMemory
    .enum Frame
        ADDRESS = 8
        BYTES = $C
    .endenum
    link a6,#-4
    movea.l [Frame::ADDRESS,a6],a0
    move.l [MenuSave],[a0]
    movea.l [Frame::BYTES,a6],a0
    move.l [MenuSaveBytes],[a0]
    ReturnGem 0
.endproc

;; Calls a function of the VDI for the AES's workstation, whose words and points are where <VdiArrays> says.
;; In: a7 = the stack, with the return address, the function, the number of points and the number of words, three words
;; Uses: d0-d2, a0-a2
.proc CallVdi
    .enum Frame
        FUNCTION = 8
        POINTS = $A
        WORDS = $C
    .endenum
    ; A5: the control.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l #VdiControl,a5
    move.w [Frame::FUNCTION,a6],[a5]
    move.w [Frame::POINTS,a6],[ControlArray::INPUT_POINTS,a5]
    move.w [Frame::WORDS,a6],[ControlArray::INPUT_WORDS,a5]
    move.w [VdiHandle],[ControlArray::HANDLE,a5]
    jsr [RunVdiCall]
    ReturnGem SAVED_A5
.endproc

;; Calls a function of the VDI that takes one word.
;; In: a7 = the stack, with the return address, the function and the word, two words
;; Uses: d0-d2, a0-a2
.proc CallVdiWithWord
    .enum Frame
        FUNCTION = 8
        WORD = $A
    .endenum
    link a6,#-4
    move.w [Frame::WORD,a6],[VdiWords]
    move.w #1,[a7]
    clr.w -[a7]
    move.w [Frame::FUNCTION,a6],-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Opens the VDI's workstation for the screen, works out the AES's measures, takes over the mouse, and asks where it is.
;; Uses: d0-d2, a0-a2
.proc OpenGemScreen
    link a6,#-4
    CallGem OpenScreenStation
    CallGem MeasureScreen
    move.l #PointerRoutine,[a7]
    move.l #MoveInterrupt,-[a7]
    move.l #ButtonInterrupt,-[a7]
    CallGem SetMouseRoutines
    addq.l #8,a7
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_READ_MOUSE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.w [VdiAnsweredPoints],[GemMouseX]
    move.w [VdiAnsweredPoints + 2],[GemMouseY]
    ReturnGem 0
.endproc

;; Has the screen show graphics, with the AES's routines for the mouse, or text without them. It does nothing when the
;; screen is so already.
;; In: a7 = the stack, with the return address and 1 for graphics or 0 for text, a word
;; Uses: d0-d2, a0-a2
.proc SetScreenKind
    .enum Frame
        IS_GRAPHICS = 8
    .endenum
    ; D7: whether it is graphics.
    link a6,#0
    movem.l d6-d7,-[a7]
    move.w [Frame::IS_GRAPHICS,a6],d7
    cmp.w [ShowsGraphics],d7
    beq Return
    move.w d7,[ShowsGraphics]
    tst.w [ShowsGraphics]
    beq ToText
    move.w #2,[a7]
    CallGem SwitchScreen
    move.l #PointerRoutine,[a7]
    move.l #MoveInterrupt,-[a7]
    move.l #ButtonInterrupt,-[a7]
    CallGem SetMouseRoutines
    addq.l #8,a7
    bra Return
    ToText:
    move.w #3,[a7]
    CallGem SwitchScreen
    CallGem PutMouseRoutinesBack
    Return:
    ReturnGem SAVED_D7
.endproc

;; Changes between the screen for text and that for graphics, or does another part of the VDI's function 5.
;; In: a7 = the stack, with the return address and <START_GRAPHICS> or <START_TEXT>, a word
;; Uses: d0-d2, a0-a2
.proc SwitchScreen
    .enum Frame
        ESCAPE = 8
    .endenum
    link a6,#-4
    move.w [Frame::ESCAPE,a6],[VdiControl + ControlArray::SUBFUNCTION]
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_ESCAPE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Prints the screen.
;; Uses: d0-d2, a0-a2
.proc PrintGemScreen
    link a6,#-4
    move.w #17,[a7]
    CallGem SwitchScreen
    ReturnGem 0
.endproc

;; Opens the VDI's workstation for the screen in the resolution of <NextResolution>, which then gets the number of the
;; one that it is.
;; Uses: d0-d2, a0-a2
.proc OpenScreenStation
    ; D7: the index.
    link a6,#0
    movem.l d6-d7,-[a7]
    clr.w d7
    bra TestIndex
    NextWord:
    movea.w d7,a0
    adda.l a0,a0
    adda.l #VdiWords,a0
    move.w #1,[a0]
    addq.w #1,d7
    TestIndex:
    cmp.w #$A,d7
    blt NextWord
    move.w #2,[VdiWords + 20]
    move.w [NextResolution],[VdiWords]
    move.l #GemLastColumn,[a7]
    move.l #VdiHandle,-[a7]
    move.l #VdiWords,-[a7]
    CallGem OpenStation
    addq.l #8,a7
    cmpi.w #319,[GemLastColumn]
    bne TestHigh
    move.w #2,[NextResolution]
    bra Done
    TestHigh:
    cmpi.w #399,[GemLastLine]
    bne IsMedium
    move.w #4,[NextResolution]
    bra Done
    IsMedium:
    move.w #3,[NextResolution]
    Done:
    clr.w [ChangesResolution]
    move.w #1,[ShowsGraphics]
    ReturnGem SAVED_D7
.endproc

;; Closes the VDI's workstation.
;; Uses: d0-d2, a0-a2
.proc CloseGemScreen
    link a6,#-4
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_CLOSE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Shows the mouse pointer, however often it was hidden.
;; Uses: d0-d2, a0-a2
.proc ForceMouse
    link a6,#-4
    clr.w [a7]
    move.w #VDI_SHOW_POINTER,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    clr.w [MouseHides]
    ReturnGem 0
.endproc

.proc HideGemMouse
    link a6,#-4
    CallGem HideMouse
    ReturnGem 0
.endproc

;; Copies a part of the screen to the memory for menus, or back. It is widened to whole words, of 16 pixels.
;; In: a7 = the stack, with the return address, the rectangle, x, y, width and height, four words, the address for its
;;   points on the screen, the address for its points in memory, the <MemoryForm> to make that of the screen, and the
;;   forms to copy from and to
;; Uses: d0-d2, a0-a2
.proc CopyWithMenuMemory
    .enum Frame
        LOCALS = -2
        X_BEFORE = -2
        X = 8
        Y = $A
        WIDTH = $C
        HEIGHT = $E
        SCREEN_CORNERS = $10
        MEMORY_CORNERS = $14
        SCREEN_FORM = $18
        SOURCE = $1C
        TARGET = $20
    .endenum
    ; A4: the memory corners. A5: the screen corners. D4: the height. D5: the width.
    link a6,#Frame::LOCALS
    movem.l d3-d7/a4-a5,-[a7]
    move.w [Frame::X,a6],d7
    move.w [Frame::Y,a6],d6
    move.w [Frame::WIDTH,a6],d5
    move.w [Frame::HEIGHT,a6],d4
    movea.l [Frame::SCREEN_CORNERS,a6],a5
    movea.l [Frame::MEMORY_CORNERS,a6],a4

    ; The rectangle is made wider to whole words of the screen.
    move.w d7,[Frame::X_BEFORE,a6]
    ext.l d7
    divs #16,d7
    asl.w #4,d7
    move.w [Frame::X_BEFORE,a6],d0
    sub.w d7,d0
    add.w d0,d5
    add.w #$F,d5
    ext.l d5
    divs #16,d5
    asl.w #4,d5
    move.w #1,[MenuSave + MemoryForm::IS_STANDARD]
    move.w d5,d0
    ext.l d0
    divs #16,d0
    move.w d0,[MenuSave + MemoryForm::LINE_WORDS]
    move.w d5,[MenuSave + MemoryForm::WIDTH]
    move.w d4,[MenuSave + MemoryForm::HEIGHT]
    CallGem HideMouse
    move.w d7,[a5]
    move.w d6,[CopyCorners::SOURCE_TOP,a5]
    move.w d7,d0
    add.w d5,d0
    subq.w #1,d0
    move.w d0,[CopyCorners::SOURCE_RIGHT,a5]
    move.w d6,d0
    add.w d4,d0
    subq.w #1,d0
    move.w d0,[CopyCorners::SOURCE_BOTTOM,a5]
    clr.w [a4]
    clr.w [CopyCorners::SOURCE_TOP,a4]
    move.w d5,d0
    subq.w #1,d0
    move.w d0,[CopyCorners::SOURCE_RIGHT,a4]
    move.w d4,d0
    subq.w #1,d0
    move.w d0,[CopyCorners::SOURCE_BOTTOM,a4]
    clr.w [a7]
    clr.w -[a7]
    clr.w -[a7]
    clr.w -[a7]
    move.l [Frame::SCREEN_FORM,a6],-[a7]
    CallGem SetForm
    adda.l #10,a7
    move.l [Frame::TARGET,a6],[a7]
    move.l [Frame::SOURCE,a6],-[a7]
    move.l #VdiPoints,-[a7]
    move.w #3,-[a7]
    CallGem VdiCopyOpaque
    adda.l #10,a7
    CallGem ShowMouse
    ReturnGem SAVED_D4 | SAVED_D5 | SAVED_D6 | SAVED_D7 | SAVED_A4 | SAVED_A5
.endproc

;; Copies what is under a rectangle into the memory for menus.
;; In: a7 = the stack, with the return address and the address of the rectangle
;; Uses: d0-d2, a0-a2
.proc SaveUnderDialog
    .enum Frame
        AREA = 8
    .endenum
    ; A5: the area.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    move.l #MenuSave,[a7]
    move.l #SourceForm,-[a7]
    move.l #SourceForm,-[a7]
    move.l #VdiPoints + CopyCorners::TARGET_LEFT,-[a7]
    move.l #VdiPoints,-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [a5],-[a7]
    CallGem CopyWithMenuMemory
    adda.l #24,a7
    ReturnGem SAVED_A5
.endproc

;; Puts what <SaveUnderDialog> has kept back on the screen.
;; In: a7 = the stack, with the return address and the address of the same rectangle
;; Uses: d0-d2, a0-a2
.proc RestoreUnderDialog
    .enum Frame
        AREA = 8
    .endenum
    ; A5: the area.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l [Frame::AREA,a6],a5
    move.l #TargetForm,[a7]
    move.l #MenuSave,-[a7]
    move.l #TargetForm,-[a7]
    move.l #VdiPoints,-[a7]
    move.l #VdiPoints + CopyCorners::TARGET_LEFT,-[a7]
    move.w [Rectangle::HEIGHT,a5],-[a7]
    move.w [Rectangle::WIDTH,a5],-[a7]
    move.w [Rectangle::Y,a5],-[a7]
    move.w [a5],-[a7]
    CallGem CopyWithMenuMemory
    adda.l #24,a7
    ReturnGem SAVED_A5
.endproc

;; Has the VDI call other routines for the mouse, and keeps the ones from before.
;; In: a7 = the stack, with the return address, the addresses of the routines for the buttons and for the movements, and
;;   a third address that nothing uses
;; Uses: d0-d2, a0-a2
.proc SetMouseRoutines
    .enum Frame
        BUTTON_ROUTINE = 8
        MOVE_ROUTINE = $C
        UNUSED = $10
    .endenum
    link a6,#-4
    clr.w [a7]
    move.l [Frame::BUTTON_ROUTINE,a6],-[a7]
    CallGem SetVdiRoutineAddress
    addq.l #4,a7
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_BUTTON_ROUTINE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l #OldButtonRoutine,[a7]
    CallGem GetSecondVdiAddress
    clr.w [a7]
    move.l [Frame::MOVE_ROUTINE,a6],-[a7]
    CallGem SetVdiRoutineAddress
    addq.l #4,a7
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_MOVE_ROUTINE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l #OldMouseRoutine,[a7]
    CallGem GetSecondVdiAddress
    ReturnGem 0
.endproc

;; Gives the VDI the routines from before <SetMouseRoutines> again.
;; Uses: d0-d2, a0-a2
.proc PutMouseRoutinesBack
    link a6,#-4
    move.l [OldButtonRoutine],[a7]
    CallGem SetVdiRoutineAddress
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_BUTTON_ROUTINE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l [OldMouseRoutine],[a7]
    CallGem SetVdiRoutineAddress
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_MOVE_ROUTINE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Gives the VDI a routine for the timer.
;; In: a7 = the stack, with the return address, the routine, and the address for the one from before
;; Out: d0 = the milliseconds between two calls of it, a word
;; Uses: d1-d2, a0-a2
.proc SetVdiRoutine
    .enum Frame
        ROUTINE = 8
        OLD_ROUTINE = $C
    .endenum
    link a6,#-4
    move.l [Frame::ROUTINE,a6],[a7]
    CallGem SetVdiRoutineAddress
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_TIMER_ROUTINE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l [Frame::OLD_ROUTINE,a6],[a7]
    CallGem GetSecondVdiAddress
    move.w [VdiAnswerWords],d0
    ReturnGem 0
.endproc

;; Gives the mouse pointer a shape.
;; In: a7 = the stack, with the return address and the address of the shape's 37 words
;; Uses: d0-d2, a0-a2
.proc SetMouseShape
    .enum Frame
        SHAPE = 8
    .endenum
    link a6,#-4
    CallGem HideMouse
    move.w #37,[a7]
    move.l [Frame::SHAPE,a6],-[a7]
    move.l [VdiWordsAddress],-[a7]
    CallGem CopyWordsDown
    addq.l #8,a7
    move.w #37,[a7]
    clr.w -[a7]
    move.w #VDI_POINTER_SHAPE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    CallGem ShowMouse
    ReturnGem 0
.endproc

;; Tells where the mouse pointer is.
;; In: a7 = the stack, with the return address and the addresses for x and y, two words
;; Uses: a0-a1
.proc GetMousePlace
    .enum Frame
        X = 8
        Y = $C
    .endenum
    link a6,#-4
    movea.l [Frame::X,a6],a0
    move.w [GemMouseX],[a0]
    movea.l [Frame::Y,a6],a0
    move.w [GemMouseY],[a0]
    ReturnGem 0
.endproc

;; Tells which of the mouse's buttons are held.
;; Out: d0 = the buttons, bit 0 the left one, a word
.proc GetMouseButtons
    link a6,#-4
    move.w [GemButtons],d0
    ReturnGem 0
.endproc

;; Hides the mouse pointer. Each call needs one of <ShowMouse> later.
;; Uses: d0-d2, a0-a2
.proc HideMouse
    link a6,#-4
    tst.w [MouseHides]
    bne StepHides
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_HIDE_POINTER,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    StepHides:
    addq.w #1,[MouseHides]
    ReturnGem 0
.endproc

;; Shows the mouse pointer again, when it has been hidden only once.
;; Uses: d0-d2, a0-a2
.proc ShowMouse
    link a6,#-4
    subq.w #1,[MouseHides]
    tst.w [MouseHides]
    bne Return
    move.w #1,[a7]
    move.w #VDI_SHOW_POINTER,-[a7]
    CallGem CallVdiWithWord
    addq.l #2,a7
    Return:
    ReturnGem 0
.endproc

;; Opens a workstation of the VDI.
;; In: a7 = the stack, with the return address, the address of the 11 words that say how, the address for the handle, a
;;   word, and the address for the 57 words that the VDI tells about it
;; Uses: d0-d2, a0-a2
.proc OpenStation
    .enum Frame
        LOCALS = -4
        ANSWERED_POINTS = -4
        WORDS = 8
        HANDLE = $C
        ANSWERS = $10
    .endenum
    ; A5: the answers.
    link a6,#Frame::LOCALS
    movem.l d7/a5,-[a7]
    movea.l [Frame::ANSWERS,a6],a5
    lea [45 * 2,a5],a0
    move.l a0,[Frame::ANSWERED_POINTS,a6]
    move.l [Frame::ANSWERED_POINTS,a6],[a7]
    CallGem SetVdiAnsweredPoints
    move.l [Frame::WORDS,a6],[a7]
    CallGem SetVdiWords
    move.l a5,[a7]
    CallGem SetVdiAnswers
    move.w #$B,[a7]
    clr.w -[a7]
    move.w #VDI_OPEN,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    movea.l [Frame::HANDLE,a6],a0
    move.w [VdiControl + ControlArray::HANDLE],[a0]
    move.l #VdiWords,[a7]
    CallGem SetVdiWords
    move.l #VdiAnswerWords,[a7]
    CallGem SetVdiAnswers
    move.l #VdiPoints,[a7]
    CallGem SetVdiPoints
    move.l #VdiAnsweredPoints,[a7]
    CallGem SetVdiAnsweredPoints
    ReturnGem SAVED_A5
.endproc

;; Draws lines: the VDI's `v_pline`.
;; In: a7 = the stack, with the return address, the number of points, a word, and the address of the points
;; Uses: d0-d2, a0-a2
.proc VdiPolyline
    .enum Frame
        COUNT = 8
        POINTS = $A
    .endenum
    link a6,#-4
    move.l [Frame::POINTS,a6],[a7]
    CallGem SetVdiPoints
    clr.w [a7]
    move.w [Frame::COUNT,a6],-[a7]
    move.w #VDI_LINES,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l #VdiPoints,[a7]
    CallGem SetVdiPoints
    ReturnGem 0
.endproc

;; Has the VDI draw only in a rectangle, or everywhere: the VDI's `vs_clip`.
;; In: a7 = the stack, with the return address, 1 for a rectangle or 0 for everywhere, a word, and the address of two
;;   corners
;; Uses: d0-d2, a0-a2
.proc VdiClip
    .enum Frame
        LOCALS = -4
        POINT_COUNT = -4
        IS_ON = 8
        CORNERS = $A
    .endenum
    ; D7: whether it is on.
    link a6,#Frame::LOCALS
    movem.l d6-d7,-[a7]
    move.w [Frame::IS_ON,a6],d7
    tst.w d7
    beq NoPoints
    moveq #2,d0
    bra CallIt
    NoPoints:
    clr.w d0
    CallIt:
    move.w d0,[Frame::POINT_COUNT,a6]
    move.l [Frame::CORNERS,a6],[a7]
    CallGem SetVdiPoints
    move.w d7,[VdiWords]
    move.w #1,[a7]
    move.w [Frame::POINT_COUNT,a6],-[a7]
    move.w #VDI_CLIP,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l #VdiPoints,[a7]
    CallGem SetVdiPoints
    ReturnGem SAVED_D7
.endproc

;; Chooses a font by its height: the VDI's `vst_height`.
;; In: a7 = the stack, with the return address, the height, a word, and the addresses for four words: the width and
;;   height of a character and of its cell
;; Uses: d0-d2, a0-a2
.proc VdiTextHeight
    .enum Frame
        HEIGHT = 8
        WIDTH = $A
        LETTER_HEIGHT = $E
        CELL_WIDTH = $12
        CELL_HEIGHT = $16
    .endenum
    ; A5: the answers.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l #VdiAnsweredPoints,a5
    clr.w [VdiPoints]
    move.w [Frame::HEIGHT,a6],[VdiPoints + 2]
    clr.w [a7]
    move.w #1,-[a7]
    move.w #VDI_TEXT_HEIGHT,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    movea.l [Frame::WIDTH,a6],a0
    move.w [a5],[a0]
    movea.l [Frame::LETTER_HEIGHT,a6],a0
    move.w [2,a5],[a0]
    movea.l [Frame::CELL_WIDTH,a6],a0
    move.w [4,a5],[a0]
    movea.l [Frame::CELL_HEIGHT,a6],a0
    move.w [6,a5],[a0]
    ReturnGem SAVED_A5
.endproc

;; Fills a rectangle: the VDI's `vr_recfl`.
;; In: a7 = the stack, with the return address, the address of two corners, and the address of a <MemoryForm>, which
;;   this function has no use for
;; Uses: d0-d2, a0-a2
.proc VdiFill
    .enum Frame
        CORNERS = 8
        FORM = $C
    .endenum
    link a6,#-4
    move.l [Frame::FORM,a6],[a7]
    CallGem SetFirstVdiAddress
    move.l [Frame::CORNERS,a6],[a7]
    CallGem SetVdiPoints
    move.w #1,[a7]
    move.w #2,-[a7]
    move.w #VDI_FILL_RECTANGLE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l #VdiPoints,[a7]
    CallGem SetVdiPoints
    ReturnGem 0
.endproc

;; Copies pixels: the VDI's `vro_cpyfm`.
;; In: a7 = the stack, with the return address, the kind of the copy, a word, the address of the corners of the source
;;   and the destination, and the forms to copy from and to, <MemoryForm>
;; Uses: d0-d2, a0-a2
.proc VdiCopyOpaque
    .enum Frame
        RULE = 8
        CORNERS = $A
        SOURCE = $E
        TARGET = $12
    .endenum
    link a6,#-4
    move.w [Frame::RULE,a6],[VdiWords]
    move.l [Frame::SOURCE,a6],[a7]
    CallGem SetFirstVdiAddress
    move.l [Frame::TARGET,a6],[a7]
    CallGem SetSecondVdiAddress
    move.l [Frame::CORNERS,a6],[a7]
    CallGem SetVdiPoints
    move.w #1,[a7]
    move.w #4,-[a7]
    move.w #VDI_COPY_OPAQUE,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l #VdiPoints,[a7]
    CallGem SetVdiPoints
    ReturnGem 0
.endproc

;; Copies a picture of one plane in two colors: the VDI's `vrt_cpyfm`.
;; In: a7 = the stack, with the return address, the write mode, a word, the address of the corners of the source and the
;;   destination, the forms to copy from and to, <MemoryForm>, and the two colors, words
;; Uses: d0-d2, a0-a2
.proc VdiCopyTransparent
    .enum Frame
        MODE = 8
        CORNERS = $A
        SOURCE = $E
        TARGET = $12
        COLOR = $16
        BACKGROUND = $18
    .endenum
    ; A5: the words.
    link a6,#0
    movem.l d7/a5,-[a7]
    movea.l #VdiWords,a5
    move.w [Frame::MODE,a6],[a5]
    move.w [Frame::COLOR,a6],[2,a5]
    move.w [Frame::BACKGROUND,a6],[4,a5]
    move.l [Frame::SOURCE,a6],[a7]
    CallGem SetFirstVdiAddress
    move.l [Frame::TARGET,a6],[a7]
    CallGem SetSecondVdiAddress
    move.l [Frame::CORNERS,a6],[a7]
    CallGem SetVdiPoints
    move.w #3,[a7]
    move.w #4,-[a7]
    move.w #VDI_COPY_TRANSPARENT,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    move.l #VdiPoints,[a7]
    CallGem SetVdiPoints
    ReturnGem SAVED_A5
.endproc

;; Converts a picture between the VDI's form and the screen's: the VDI's `vr_trnfm`.
;; In: a7 = the stack, with the return address, and the forms to convert from and to, <MemoryForm>
;; Uses: d0-d2, a0-a2
.proc VdiConvertForm
    .enum Frame
        SOURCE = 8
        TARGET = $C
    .endenum
    link a6,#-4
    move.l [Frame::SOURCE,a6],[a7]
    CallGem SetFirstVdiAddress
    move.l [Frame::TARGET,a6],[a7]
    CallGem SetSecondVdiAddress
    clr.w [a7]
    clr.w -[a7]
    move.w #VDI_CONVERT_FORM,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc

;; Sets the width of lines: the VDI's `vsl_width`.
;; In: a7 = the stack, with the return address and the width, a word
;; Uses: d0-d2, a0-a2
.proc VdiLineWidth
    .enum Frame
        WIDTH = 8
    .endenum
    link a6,#-4
    move.w [Frame::WIDTH,a6],[VdiPoints]
    clr.w [VdiPoints + 2]
    clr.w [a7]
    move.w #1,-[a7]
    move.w #VDI_LINE_WIDTH,-[a7]
    CallGem CallVdi
    addq.l #4,a7
    ReturnGem 0
.endproc
