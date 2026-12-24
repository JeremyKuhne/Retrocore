; retrocore: style=strict
;; TOS: THE AES'S CALLS OF THE VDI
;;
;; How the AES calls the VDI, and what it does with the screen and the mouse pointer through it.

.if TOS_VERSION < $104
;; Gets the memory for what is under a menu or an alert, 13,312 bytes.
;; Out: MenuSave = its address
;; Uses: d0-d2, a0-a2
.proc MakeMenuSave
    clr.l -[a7]
    clr.l -[a7]
    pea [MenuSave]
    CallGem SetForm
    pea [MENU_SAVE_BYTES]
    CallGem CallMalloc, CallMalloc2
    move.l d0,[MenuSave]
    lea [16,a7],a7
    rts
.endproc
.endif

;; Gives back the memory for what is under a menu.
;; Uses: d0-d2, a0-a2
.proc FreeMenuSave
    move.l [MenuSave],-[a7]
    CallGem CallMfree
    addq.l #4,a7
    rts
.endproc

;; Tells where the memory for what is under a menu is and how large it is.
;; In: a7 = the stack, with the return address and the addresses for two longs
;; Uses: a0
.proc GetMenuMemory
    .enum Frame
        ADDRESS = 4
        BYTES = 8
    .endenum
    movea.l [Frame::ADDRESS,a7],a0
    move.l [MenuSave],[a0]
    movea.l [Frame::BYTES,a7],a0
    move.l [MenuSaveBytes],[a0]
    rts
.endproc

;; Calls a function of the VDI for the AES's workstation, whose words and points are where <VdiArrays> says.
;; In: a7 = the stack, with the return address, the function, the number of points and the number of words, three words
;; Uses: d0-d2, a0-a2
.proc CallVdi
    lea [4,a7],a0
    lea [VdiControl],a1

    ; The function and the number of points come first, and the number of words is behind that of the answered points.
    move.l [a0]+,[a1]+
    addq.l #ControlArray::INPUT_WORDS - ControlArray::OUTPUT_POINTS,a1
    move.w [a0]+,[a1]
    addq.l #ControlArray::HANDLE - ControlArray::INPUT_WORDS,a1
    move.w [VdiHandle],[a1]
    jmp [RunVdiCall]
.endproc

;; Calls a function of the VDI that takes one word.
;; In: a7 = the stack, with the return address, the function and the word, two words
;; Uses: d0-d2, a0-a2
.proc CallVdiWithWord
    .enum Frame
        VALUE = 6
        FUNCTION = 8
    .endenum
    move.w [Frame::VALUE,a7],[VdiWords]
    move.l #1,-[a7]
    move.w [Frame::FUNCTION,a7],-[a7]
    bsr CallVdi
    addq.l #6,a7
    rts
.endproc

;; Opens the VDI's workstation for the screen, works out the AES's measures, takes over the mouse, and asks where it is.
;; Uses: d0-d2, a0-a2
.proc OpenGemScreen
    bsr OpenScreenStation
    CallGem MeasureScreen
    bsr TakeMouseRoutines
    moveq #VDI_READ_MOUSE,d0
    bsr.w CallVdiFunction
    lea [VdiAnsweredPoints],a0
    move.w [a0]+,[GemMouseX]
    move.w [a0]+,[GemMouseY]
    rts
.endproc

;; Has the screen show graphics, with the AES's routines for the mouse, or text without them. It does nothing when the
;; screen is so already.
;; In: a7 = the stack, with the return address and 1 for graphics or 0 for text, a word
;; Uses: d0-d2, a0-a2
.proc SetScreenKind
    .enum Frame
        KIND = 4
    .endenum
    move.w [Frame::KIND,a7],d0
    lea [ShowsGraphics],a1
    cmp.w [a1],d0
    beq TakeMouseRoutines::Return
    move.w d0,[a1]
    beq TakeMouseRoutines::StartText
    moveq #START_GRAPHICS,d0
    bsr CallScreenPart
    ; It goes on in <TakeMouseRoutines>.
.endproc

;; Has the VDI call the AES's routines for the mouse.
;; Uses: d0-d2, a0-a2
.proc TakeMouseRoutines
    ; The third routine isn't taken: <SetMouseRoutines> doesn't look at it.
    pea [PointerRoutine]
    pea [MoveInterrupt]
    pea [ButtonInterrupt]
    bsr.w SetMouseRoutines
    lea [$C,a7],a7
    Return:
    rts
    StartText:
    moveq #START_TEXT,d0
    bsr CallScreenPart
    bra.w PutMouseRoutinesBack
.endproc

;; Prints the screen.
;; Uses: d0-d2, a0-a2
.proc PrintGemScreen
    moveq #PRINT_SCREEN,d0
    bra CallScreenPart
.endproc

;; Changes between the screen for text and that for graphics, or does another part of the VDI's function 5.
;; In: a7 = the stack, with the return address and <START_GRAPHICS> or <START_TEXT>, a word
;; Uses: d0-d2, a0-a2
.proc SwitchScreen
    .enum Frame
        PART = 4
    .endenum
    move.w [Frame::PART,a7],d0
    ; It goes on in <CallScreenPart>.
.endproc

;; Calls a part of the VDI's function 5.
;; In: d0 = the part, a word
;; Uses: d0-d2, a0-a2
.proc CallScreenPart
    move.w d0,[VdiControl + ControlArray::SUBFUNCTION]
    moveq #VDI_ESCAPE,d0
    bra.w CallVdiFunction
.endproc

;; Opens the VDI's workstation for the screen in the resolution of <NextResolution>, which then gets the number of the
;; one that it is.
;; Uses: d0-d2, a0-a2
.proc OpenScreenStation
    lea [VdiWords],a1
    movea.l a1,a2
    moveq #10 - 1,d0
    SetNextWord:
    move.w #1,[a1]+
    dbf d0,SetNextWord

    ; The words are 1 but for the last, which says that the coordinates are pixels, and the first, the device's number,
    ; which stands for the resolution.
    move.w #2,[a1]
    .if TOS_VERSION >= $162
    lea [DeviceNumbers],a0
    lea [DeviceResolutions],a1
    FindDevice:
    move.w [a1]+,d0
    tst.w [a0]+
    cmp.w [NextResolution],d0
    bne FindDevice
    move.w -[a0],[a2]
    .else
    move.w [NextResolution],[a2]
    .endif
    pea [GemLastColumn]
    pea [VdiHandle]
    pea [a2]
    bsr.w OpenStation
    lea [$C,a7],a7

    ; The resolution from the size: what the VDI's device has, whatever was asked for.
    .if TOS_VERSION >= $162
    lea [GemLastColumn],a1
    lea [NextResolution],a2
    move.w #GemResolution::TT_HIGH,[a2]
    cmpi.w #639,[a1]
    bne TestNarrow
    tst.w [a1]+
    cmpi.w #199,[a1]
    bne TestHigh
    move.w #GemResolution::MEDIUM,[a2]
    bra Done
    TestHigh:
    cmpi.w #399,[a1]
    bne IsTtMedium
    move.w #GemResolution::HIGH,[a2]
    bra Done
    IsTtMedium:
    move.w #GemResolution::TT_MEDIUM,[a2]
    bra Done
    TestNarrow:
    cmpi.w #319,[a1]+
    bne Done
    cmpi.w #199,[a1]
    bne IsTtLow
    move.w #GemResolution::LOW,[a2]
    bra Done
    IsTtLow:
    move.w #GemResolution::TT_LOW,[a2]
    .else
    ; 640 by 200 is what is neither 320 pixels wide nor 400 lines high.
    lea [GemLastColumn],a1
    lea [NextResolution],a2
    move.w #3,[a2]
    cmpi.w #319,[a1]+
    bne TestHigh
    move.w #2,[a2]
    bra Done
    TestHigh:
    cmpi.w #399,[a1]
    bne Done
    move.w #4,[a2]
    .endif
    Done:
    clr.w [ChangesResolution]
    move.w #1,[ShowsGraphics]
    rts
.endproc

;; Closes the VDI's workstation.
;; Uses: d0-d2, a0-a2
.proc CloseGemScreen
    moveq #VDI_CLOSE,d0
    bra.w CallVdiFunction
.endproc

;; Shows the mouse pointer, however often it was hidden.
;; Uses: d0-d2, a0-a2
.proc ForceMouse
    clr.w -[a7]
    move.w #VDI_SHOW_POINTER,-[a7]
    bsr.w CallVdiWithWord
    addq.l #4,a7
    clr.w [MouseHides]
    rts
.endproc

;; Copies a part of the screen to the memory for menus, or back. It is widened to whole words, of 16 pixels.
;; In: a7 = the stack, with the return address, the rectangle, x, y, width and height, four words, the address for its
;;   points on the screen, the address for its points in memory, the <MemoryForm> to make that of the screen, and the
;;   forms to copy from and to
;; Uses: d0-d2, a0-a2
.proc CopyWithMenuMemory
    ; D0: the first word's place in a line. D1: the width, with y in the high word. D2: the height.
    lea [4,a7],a0
    move.w [a0]+,d0
    move.l [a0]+,d1
    move.w [a0]+,d2
    add.w d0,d1
    subq.w #1,d1
    lsr.w #4,d0
    lsr.w #4,d1
    sub.w d0,d1
    addq.w #1,d1

    ; The form for the memory: its height, the words of a line, the planes one after the other, and the width.
    lea [MenuSave + MemoryForm::IS_STANDARD],a1
    move.w #1,[a1]
    move.w d1,-[a1]
    move.w d2,-[a1]
    lsl.w #4,d1
    move.w d1,-[a1]

    ; The points are the corners at the upper left and at the lower right.
    movea.l [a0]+,a1
    movea.l [a0]+,a2
    clr.l [a2]+
    subq.w #1,d1
    move.w d1,[a2]+
    subq.w #1,d2
    move.w d2,[a2]+
    lsl.w #4,d0
    move.w d0,[a1]+
    add.w d0,d1
    move.l d1,[a1]+
    swap d1
    add.w d1,d2
    move.w d2,[a1]+
    clr.l -[a7]
    clr.l -[a7]
    move.l [a0]+,-[a7]
    CallGem SetForm
    bsr.w HideMouse

    ; The forms are the last two arguments.
    lea [$28,a7],a0
    move.l [a0],-[a7]
    move.l -[a0],-[a7]
    pea [VdiPoints]
    move.w #3,-[a7]
    bsr.w VdiCopyOpaque
    lea [$1A,a7],a7
    bra.w ShowMouse
.endproc

;; Copies what is under a rectangle into the memory for menus.
;; In: a7 = the stack, with the return address and the address of the rectangle
;; Uses: d0-d2, a0-a2
.proc SaveUnderDialog
    pea [MenuSave]
    lea [SourceForm],a1
    pea [a1]
    pea [a1]
    pea [VdiPoints + 8]
    pea [VdiPoints]
    movea.l [$18,a7],a0
    move.l [4,a0],-[a7]
    move.l [a0],-[a7]
    bsr.w CopyWithMenuMemory
    lea [$1C,a7],a7
    rts
.endproc

;; Puts what <SaveUnderDialog> has kept back on the screen.
;; In: a7 = the stack, with the return address and the address of the same rectangle
;; Uses: d0-d2, a0-a2
.proc RestoreUnderDialog
    lea [TargetForm],a1
    pea [a1]
    pea [MenuSave]
    pea [a1]
    pea [VdiPoints]
    pea [VdiPoints + 8]
    movea.l [$18,a7],a0
    move.l [4,a0],-[a7]
    move.l [a0],-[a7]
    bsr.w CopyWithMenuMemory
    lea [$1C,a7],a7
    rts
.endproc

;; Has the VDI call other routines for the mouse, and keeps the ones from before.
;; In: a7 = the stack, with the return address and the addresses of the routines for the buttons and for the movements
;; Uses: d0-d2, a0-a2
.proc SetMouseRoutines
    .enum Frame
        BUTTON_ROUTINE = 4
        MOVE_ROUTINE = 8
    .endenum
    move.l [Frame::BUTTON_ROUTINE,a7],[VdiControl + ControlArray::FIRST]
    moveq #VDI_BUTTON_ROUTINE,d0
    bsr.w CallVdiFunction
    move.l [VdiControl + ControlArray::SECOND],[OldButtonRoutine]
    move.l [Frame::MOVE_ROUTINE,a7],[VdiControl + ControlArray::FIRST]
    moveq #VDI_MOVE_ROUTINE,d0
    bsr.w CallVdiFunction
    move.l [VdiControl + ControlArray::SECOND],[OldMouseRoutine]
    rts
.endproc

;; Gives the VDI the routines from before <SetMouseRoutines> again.
;; Uses: d0-d2, a0-a2
.proc PutMouseRoutinesBack
    move.l [OldButtonRoutine],[VdiControl + ControlArray::FIRST]
    moveq #VDI_BUTTON_ROUTINE,d0
    bsr.w CallVdiFunction
    move.l [OldMouseRoutine],[VdiControl + ControlArray::FIRST]
    moveq #VDI_MOVE_ROUTINE,d0
    bra.w CallVdiFunction
.endproc

;; Gives the VDI a routine for the timer.
;; In: a7 = the stack, with the return address, the routine, and the address for the one from before
;; Out: d0 = the milliseconds between two calls of it, a word
;; Uses: d1-d2, a0-a2
.proc SetVdiRoutine
    .enum Frame
        ROUTINE = 4
        OLD = 8
    .endenum
    move.l [Frame::ROUTINE,a7],[VdiControl + ControlArray::FIRST]
    moveq #VDI_TIMER_ROUTINE,d0
    bsr.w CallVdiFunction
    movea.l [Frame::OLD,a7],a0
    move.l [VdiControl + ControlArray::SECOND],[a0]
    move.w [VdiAnswerWords],d0
    rts
.endproc

.if TOS_VERSION < $206
;; Gives the mouse pointer a shape.
;; In: a7 = the stack, with the return address and the address of the shape's 37 words
;; Uses: d0-d2, a0-a2
.proc SetMouseShape
    .enum Frame
        SHAPE = 4
    .endenum
    bsr HideMouse
    moveq #37 - 1,d0
    movea.l [Frame::SHAPE,a7],a0
    movea.l [VdiWordsAddress],a1
    CopyWord:
    move.w [a0]+,[a1]+
    dbf d0,CopyWord
    moveq #0,d0 ; `vsc_form`
    bsr.w CallVdiFromList
    bra ShowMouse
.endproc
.endif

;; Tells where the mouse pointer is.
;; In: a7 = the stack, with the return address and the addresses for x and y, two words
;; Uses: a0-a1
.proc GetMousePlace
    lea [4,a7],a0
    movea.l [a0]+,a1
    move.w [GemMouseX],[a1]
    movea.l [a0]+,a1
    move.w [GemMouseY],[a1]
    rts
.endproc

;; Tells which of the mouse's buttons are held.
;; Out: d0 = the buttons, bit 0 the left one, a word
.proc GetMouseButtons
    move.w [GemButtons],d0
    rts
.endproc

;; Hides the mouse pointer. Each call needs one of <ShowMouse> later.
;; Uses: d0-d2, a0-a2
.proc HideMouse
    tst.w [MouseHides]
    bne CountIt
    moveq #VDI_HIDE_POINTER,d0
    bsr.w CallVdiFunction
    clr.w [MouseIsShown]
    CountIt:
    addq.w #1,[MouseHides]
    rts
.endproc

;; Shows the mouse pointer again, when it has been hidden only once.
;; Uses: d0-d2, a0-a2
.proc ShowMouse
    moveq #1,d0
    sub.w d0,[MouseHides]
    bne Return
    move.w d0,-[a7]
    move.w #VDI_SHOW_POINTER,-[a7]
    bsr.w CallVdiWithWord
    addq.l #4,a7
    move.w #1,[MouseIsShown]
    Return:
    rts
.endproc

;; Opens a workstation of the VDI.
;; In: a7 = the stack, with the return address, the address of the 11 words that say how, the address for the handle, a
;;   word, and the address for the 57 words that the VDI tells about it
;; Uses: d0-d2, a0-a2
.proc OpenStation
    .enum Frame
        WORDS = 4
        HANDLE = 8
        ANSWERS = $C
    .endenum
    move.l [Frame::WORDS,a7],[VdiArrays + ArrayAddresses::WORDS]
    movea.l [Frame::ANSWERS,a7],a1

    ; The last 12 of them are answered as points.
    move.l a1,[VdiArrays + ArrayAddresses::ANSWERS]
    lea [90,a1],a1
    move.l a1,[VdiArrays + ArrayAddresses::ANSWERED_POINTS]
    moveq #3,d0 ; `v_opnwk`
    bsr.w CallVdiFromList
    movea.l [Frame::HANDLE,a7],a1
    move.w [VdiControl + ControlArray::HANDLE],[a1]
    move.l #VdiWords,[VdiArrays + ArrayAddresses::WORDS]
    move.l #VdiAnswerWords,[VdiArrays + ArrayAddresses::ANSWERS]
    move.l #VdiAnsweredPoints,[VdiArrays + ArrayAddresses::ANSWERED_POINTS]
    rts
.endproc

;; Draws lines: the VDI's `v_pline`.
;; In: a7 = the stack, with the return address, the number of points, a word, and the address of the points
;; Uses: d0-d2, a0-a2
.proc VdiPolyline
    lea [4,a7],a0
    clr.w -[a7]
    move.w [a0]+,-[a7]
    move.w #VDI_LINES,-[a7]
    bsr.w TakePoints
    bra.w CallVdiFromList::CallIt
.endproc

;; Has the VDI draw only in a rectangle, or everywhere: the VDI's `vs_clip`.
;; In: a7 = the stack, with the return address, 1 for a rectangle or 0 for everywhere, a word, and the address of two
;;   corners
;; Uses: d0-d2, a0-a2
.proc VdiClip
    lea [4,a7],a0
    move.w [a0]+,[VdiWords]
    bsr.w TakePoints
    moveq #6,d0 ; `vs_clip`
    bra.w CallVdiFromList
.endproc

;; Chooses a font by its height: the VDI's `vst_height`.
;; In: a7 = the stack, with the return address, the height, a word, and the addresses for four words: the width and
;;   height of a character and of its cell
;; Uses: d0-d2, a0-a2
.proc VdiTextHeight
    .enum Frame
        HEIGHT = 4
    .endenum
    lea [VdiPoints],a1
    clr.w [a1]+
    move.w [Frame::HEIGHT,a7],[a1]+
    moveq #9,d0 ; `vst_height`
    bsr.w CallVdiFromList
    lea [VdiAnsweredPoints],a0
    lea [6,a7],a1
    movea.l [a1]+,a2
    move.w [a0]+,[a2]
    movea.l [a1]+,a2
    move.w [a0]+,[a2]
    movea.l [a1]+,a2
    move.w [a0]+,[a2]
    movea.l [a1]+,a2
    move.w [a0]+,[a2]
    rts
.endproc

;; Fills a rectangle: the VDI's `vr_recfl`.
;; In: a7 = the stack, with the return address, the address of two corners, and the address of a <MemoryForm>, which
;;   this function has no use for
;; Uses: d0-d2, a0-a2
.proc VdiFill
    lea [4,a7],a0
    bsr TakePoints
    move.l [a0]+,[VdiControl + ControlArray::FIRST]
    moveq #12,d0 ; `vr_recfl`
    bra CallVdiFromList
.endproc

;; Copies pixels: the VDI's `vro_cpyfm`.
;; In: a7 = the stack, with the return address, the kind of the copy, a word, the address of the corners of the source
;;   and the destination, and the forms to copy from and to, <MemoryForm>
;; Uses: d0-d2, a0-a2
.proc VdiCopyOpaque
    lea [4,a7],a0
    move.w [a0]+,[VdiWords]
    bsr TakePoints
    bsr TakeForms
    moveq #15,d0 ; `vro_cpyfm`
    bra CallVdiFromList
.endproc

;; Copies a picture of one plane in two colors: the VDI's `vrt_cpyfm`.
;; In: a7 = the stack, with the return address, the write mode, a word, the address of the corners of the source and the
;;   destination, the forms to copy from and to, <MemoryForm>, and the two colors, words
;; Uses: d0-d2, a0-a2
.proc VdiCopyTransparent
    lea [4,a7],a0
    lea [VdiWords],a2
    move.w [a0]+,[a2]+
    bsr TakePoints
    bsr TakeForms
    move.l [a0]+,[a2]+
    moveq #18,d0 ; `vrt_cpyfm`
    bra CallVdiFromList
.endproc

;; Converts a picture between the VDI's form and the screen's: the VDI's `vr_trnfm`.
;; In: a7 = the stack, with the return address, and the forms to convert from and to, <MemoryForm>
;; Uses: d0-d2, a0-a2
.proc VdiConvertForm
    lea [4,a7],a0
    bsr TakeForms
    moveq #VDI_CONVERT_FORM,d0
    bra CallVdiFunction
.endproc

;; Sets the width of lines: the VDI's `vsl_width`.
;; In: a7 = the stack, with the return address and the width, a word
;; Uses: d0-d2, a0-a2
.proc VdiLineWidth
    .enum Frame
        WIDTH = 4
    .endenum
    lea [VdiPoints],a1
    move.w [Frame::WIDTH,a7],[a1]+
    clr.w [a1]
    moveq #21,d0 ; `vsl_width`
    bra CallVdiFromList
.endproc

;; Takes the addresses of two forms among the arguments for the VDI's call.
;; In: a0 = the address of the two addresses
;; Out: a0 = the address behind them
;; Uses: a1
.proc TakeForms
    lea [VdiControl + ControlArray::FIRST],a1
    move.l [a0]+,[a1]+
    move.l [a0]+,[a1]+
    rts
.endproc

;; Takes the address of the points among the arguments for the VDI's call.
;; In: a0 = the address of the address
;; Out: a0 = the address behind it
.proc TakePoints
    move.l [a0]+,[VdiArrays + ArrayAddresses::POINTS]
    rts
.endproc

;; Calls a function of the VDI that takes neither words nor points.
;; In: d0 = the function, a word
;; Uses: d0-d2, a0-a2
.proc CallVdiFunction
    clr.l -[a7]
    bra CallVdiFromList::PushFunction
.endproc

;; Calls a function of the VDI from <VdiFunctions>.
;; In: d0 = the place of its three bytes there, a word
;; Uses: d0-d2, a0-a2
.proc CallVdiFromList
    lea [VdiFunctions,pc,d0.w],a2
    clr.w d0
    move.b [a2]+,d0
    move.w d0,-[a7]
    move.b [a2]+,d0
    move.w d0,-[a7]
    move.b [a2]+,d0
    PushFunction:
    move.w d0,-[a7]
    CallIt:
    CallNear CallVdi
    addq.l #6,a7

    ; The next call takes the points from <VdiPoints> again.
    move.l #VdiPoints,[VdiArrays + ArrayAddresses::POINTS]
    rts
.endproc

;; What <CallVdiFromList> takes for each function: how many words and points it has, and its number.
VdiFunctions:
    .byte 37, 0, 111 ; `vsc_form`
    .byte 11, 0, VDI_OPEN
    .byte 1, 2, 129 ; `vs_clip`
    .byte 0, 1, 12 ; `vst_height`
    .byte 1, 2, 114 ; `vr_recfl`
    .byte 1, 4, 109 ; `vro_cpyfm`
    .byte 3, 4, 121 ; `vrt_cpyfm`
    .byte 0, 1, 16 ; `vsl_width`

.if TOS_VERSION >= $162
;; The numbers of the VDI's devices, for the resolution at the same place in <DeviceResolutions>. 5 and 7 stand
;; beside the low resolution too, but the search always ends at the 2 before them.
DeviceNumbers:
    .dbyt 0, 2, 5, 7, 3, 4, 6, 8, 9

;; The resolutions of <NextResolution> as <OpenScreenStation> looks for them.
DeviceResolutions:
    .dbyt 0, GemResolution::LOW, GemResolution::LOW, GemResolution::LOW, GemResolution::MEDIUM, GemResolution::HIGH
    .dbyt GemResolution::TT_MEDIUM, GemResolution::TT_HIGH, GemResolution::TT_LOW
.endif
