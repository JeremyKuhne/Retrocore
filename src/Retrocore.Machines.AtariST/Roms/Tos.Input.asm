; retrocore: style=strict
;; TOS: THE VDI'S SCREEN, TIMER AND INPUT
;;
;; What prepares the screen, the timer and the mouse for a workstation and gives them back, what asks the keyboard and
;; the mouse, and the choice of the routines that draw with the blitter or without it. Tos.asm describes the system as a
;; whole.

;; Tells which of the keyboard's shift keys are down.
;; Out: d0 = the lowest four bits of <ShiftKeys> in its low word
.proc AskShiftKeys
    move.b [ShiftKeys],d0
    andi.w #$0F,d0

    ; A program's routines that aren't there, and the VDI's functions that do nothing on a screen, come here.
    DoNothing:
    rts
.endproc

;; The VDI's function 3: clears the screen. From TOS 1.04 on it keeps D0.
;; Uses: d0-d2, a0-a2
.proc ClearPicture
    .if TOS_VERSION >= $104
    move.l d0,-[a7]
    move.w [ScreenPlanes],d0
    mulu [ScreenWidth],d0
    mulu [ScreenHeight],d0
    lsr.l #3,d0
    .endif
    .if TOS_VERSION >= $102
    move.l [_v_bas_ad],-[a7]
    .endif
    .if TOS_VERSION < $104
    .if TOS_VERSION >= $102
    addi.l #400 * 80,[a7]
    .endif
    .else
    add.l d0,[a7]
    .endif
    .if TOS_VERSION >= $102
    move.l [_v_bas_ad],-[a7]
    jsr [ClearMemory]
    addq.l #8,a7
    .endif
    .if TOS_VERSION >= $104
    move.l [a7]+,d0
    .endif
    .if TOS_VERSION < $102
    movea.l [_v_bas_ad],a0
    move.w #400 * 80 / 4 - 1,d0
    moveq #0,d1
    NextLong:
    move.l d1,[a0]+
    dbf d0,NextLong
    .endif
    Return:
    rts
.endproc

;; Takes the timer and the mouse for the VDI, hides the text cursor and clears the screen.
.proc TakeScreen
    .if TOS_VERSION < $102
    move.l #ClearPicture::Return,[UserTimer]
    .else
    move.l #AskShiftKeys::DoNothing,[UserTimer]
    .endif
    move sr,-[a7]
    ori #HIGHEST_LEVEL,sr
    pea [VdiTimer]
    move.w #TIMER_VECTOR,-[a7]
    move.w #BIOS_EXCEPTION,-[a7]
    trap #13
    addq.l #8,a7
    move.l d0,[NextTimer]
    move [a7]+,sr
    bsr.w StartMouse
    .if TOS_VERSION < $102
    bsr.w HideCursor
    .else
    bsr.w HideCursorNow
    .endif
    bra ClearPicture
.endproc

;; The VDI's function 118: takes a program's routine for each tick of the timer, and answers with the one before it and
;; with the milliseconds from a tick to the next.
.proc ExchangeTimerRoutine
    movea.l [CallControl],a0
    move sr,-[a7]
    ori #HIGHEST_LEVEL,sr
    move.l [UserTimer],[ControlArray::SECOND,a0]
    move.l [ControlArray::FIRST,a0],[UserTimer]
    move [a7]+,sr
    move.w #BIOS_TICK_LENGTH,-[a7]
    trap #13
    addq.l #2,a7
    movea.l [IntegerOutput],a0
    move.w d0,[a0]
    rts
.endproc

.if TOS_VERSION < $102

;; Gives the screen the resolution that a program opens its workstation with, and the colors that go with it. A
;; monochrome monitor keeps its own resolution.
;; In: IntegerInput = the device's number: 1 for the resolution as it is, 3 for the middle one, and any other for the
;;   low one
;; Out: d0 = the resolution that the screen has now, from 1 on
;; Uses: d1-d2, a0-a2
.proc SetScreenMode
    move.w #GET_RESOLUTION_CALL,-[a7]
    trap #14
    addq.l #2,a7
    move.b d0,d2
    cmp.b #2,d2
    beq.w KeepHigh
    movea.l [IntegerInput],a0
    move.w [a0],d0
    cmp.w #1,d0
    bne TestMiddle
    tst.b d2
    beq UseLowColors
    bra UseMiddleColors
    TestMiddle:
    cmp.w #3,d0
    beq UseMiddle
    tst.b d2
    beq UseLowColors
    clr.w -[a7]
    move.l #$FFFFFFFF,-[a7]
    move.l #$FFFFFFFF,-[a7]
    move.w #SET_SCREEN_CALL,-[a7]
    trap #14
    adda.l #$C,a7
    UseLowColors:
    pea [SixteenColors]
    move.w #SET_PALETTE_CALL,-[a7]
    trap #14
    addq.l #6,a7
    moveq #1,d0
    rts
    UseMiddle:
    cmp.b #1,d2
    beq UseMiddleColors
    move.w #1,-[a7]
    move.l #$FFFFFFFF,-[a7]
    move.l #$FFFFFFFF,-[a7]
    move.w #SET_SCREEN_CALL,-[a7]
    trap #14
    adda.l #$C,a7
    UseMiddleColors:
    pea [FourColors]
    move.w #SET_PALETTE_CALL,-[a7]
    trap #14
    addq.l #6,a7
    moveq #2,d0
    rts
    KeepHigh:
    pea [FourColors]
    move.w #SET_PALETTE_CALL,-[a7]
    trap #14
    addq.l #6,a7
    moveq #3,d0
    rts
.endproc

.else

;; Gives the screen the resolution that a program opens its workstation with, and the colors that go with it. A
;; monochrome monitor keeps its own resolution.
;; In: IntegerInput = the device's number: 1 for the resolution as it is, 3 for the middle one, and any other for the
;;   low one
;; Out: d0 = the resolution that the screen has now, from 1 on
;; Uses: d1-d2, a0-a2
.proc SetScreenMode
    move.w #GET_RESOLUTION_CALL,-[a7]
    trap #14
    addq.l #2,a7
    move.b d0,d2
    cmp.b #2,d2
    beq KeepHigh
    movea.l [IntegerInput],a0
    move.w [a0],d0
    cmp.w #1,d0
    bne TestMiddle
    tst.b d2
    beq UseLowColors
    bra UseMiddleColors
    TestMiddle:
    cmp.w #3,d0
    beq UseMiddle
    tst.b d2
    beq UseLowColors
    clr.w -[a7]
    moveq #-1,d0
    move.l d0,-[a7]
    move.l d0,-[a7]
    move.w #SET_SCREEN_CALL,-[a7]
    trap #14
    lea [$C,a7],a7
    UseLowColors:
    pea [SixteenColors]
    move.w #SET_PALETTE_CALL,-[a7]
    trap #14
    addq.l #6,a7
    moveq #1,d0
    rts
    UseMiddle:
    moveq #1,d0
    cmp.b d0,d2
    beq UseMiddleColors
    move.w d0,-[a7]
    moveq #-1,d0
    move.l d0,-[a7]
    move.l d0,-[a7]
    move.w #SET_SCREEN_CALL,-[a7]
    trap #14
    lea [$C,a7],a7
    UseMiddleColors:
    pea [FourColors]
    move.w #SET_PALETTE_CALL,-[a7]
    trap #14
    addq.l #6,a7
    moveq #2,d0
    rts
    KeepHigh:
    pea [FourColors]
    move.w #SET_PALETTE_CALL,-[a7]
    trap #14
    addq.l #6,a7
    moveq #3,d0
    rts

.endproc

.endif

;; The colors of the middle resolution, which the high one gets too: white, red, green and black.
FourColors:
    .if TOS_VERSION >= $106
    .dbyt $0FFF, $0F00, $00F0, 0
    .else
    .dbyt $0777, $0700, $0070, 0
    .endif

;; The colors of the low resolution.
SixteenColors:
    .if TOS_VERSION >= $106
    .dbyt $0FFF, $0F00, $00F0, $0FF0, $000F, $0F0F, $00FF, $0555
    .dbyt $0333, $0F33, $03F3, $0FF3, $033F, $0F3F, $03FF, 0
    .else
    .dbyt $0777, $0700, $0070, $0770, $0007, $0707, $0077, $0555
    .dbyt $0333, $0733, $0373, $0773, $0337, $0737, $0377, 0
    .endif

;; The timer's routine: calls <UserTimer>, and goes on to the routine that was there before.
.proc VdiTimer
    movem.l d0-d7/a0-a6,-[a7]
    movea.l [UserTimer],a0
    jsr [a0]
    movem.l [a7]+,d0-d7/a0-a6
    move.l [NextTimer],-[a7]
    rts
.endproc

;; Gives back the timer and the mouse, clears the screen and shows the text cursor.
.proc GiveBackScreen
    move.l [NextTimer],-[a7]
    move.w #TIMER_VECTOR,-[a7]
    move.w #BIOS_EXCEPTION,-[a7]
    trap #13
    addq.l #8,a7
    bsr.w StopMouse
    bsr.w ClearPicture
    .if TOS_VERSION < $102
    bsr.w ShowCursorNow
    rts
    .else
    bra.w ShowCursorNow
    .endif
.endproc

;; What the VDI asks for the valuator, which there isn't one of: always answers the same. A fault of TOS 1.02: D0 stays
;; as it was.
;; Out: d0 = 1, but not in TOS 1.02; InputCharacter = 1
.proc AskValuator
    .if TOS_VERSION >= $102
    move.w #1,[InputCharacter]
    .endif
    .if TOS_VERSION >= $104
    moveq #1,d0
    .endif
    .if TOS_VERSION < $102
    AskValuator:
    moveq #1,d0
    move.w d0,[InputCharacter]
    .endif
    rts
.endproc

.if TOS_VERSION >= $104
;; Asks whether the mouse has moved, a button has changed, pressed or let go, or a key was pressed. A button's answer is
;; $20 for the left one and $21 for the right one.
;; Out: d0 = 0 for nothing, 1 for a button's change or a key, 2 for a movement, and 3 for both; Y1 = the pointer's
;;   place, with <X1>; InputCharacter = the button or key
;; Uses: d1-d2, a0-a2
.proc AskLocator
    moveq #3,d1

    ; The news in <MouseState> are taken, and the buttons stay in it.
    move sr,d0
    ori #HIGHEST_LEVEL,sr
    move.b [MouseState],d2
    and.b d1,[MouseState]
    move.l [PointerX],[X1]
    move d0,sr
    clr.w d0
    btst #5,d2
    beq TestButtons
    addq.w #2,d0
    TestButtons:
    and.b #$C0,d2
    beq AskKey
    move.w #$20,d1
    btst #6,d2
    bne KeepButton
    addq.w #1,d1
    KeepButton:
    move.w d1,[InputCharacter]
    addq.w #1,d0
    rts
    AskKey:
    move.w d0,-[a7]
    bsr AskKeyboard
    add.w [a7]+,d0
    rts
.endproc
.endif

;; Asks whether a key was pressed.
;; Out: d0 = 0 for none, or 1; InputCharacter = the key: its number in the high byte, and its character
;; Uses: d1-d2, a0-a2
.proc AskKeyboard
    move.w #2,-[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    trap #13
    .if TOS_VERSION >= $104
    addq.l #4,a7
    .endif
    tst.w d0
    beq Return
    .if TOS_VERSION < $104
    move.w #2,[a7]
    .else
    move.w #2,-[a7]
    move.w #2,-[a7]
    .endif
    trap #13
    addq.l #4,a7
    move.l d0,d1
    swap d1
    lsl.w #8,d1
    or.w d1,d0
    move.w d0,[InputCharacter]
    moveq #1,d0
    .if TOS_VERSION < $104
    rts
    Return:
    addq.l #4,a7
    moveq #0,d0
    .else
    Return:
    .endif
    rts
.endproc

;; Has the mouse move the pointer: sets the routines that programs can exchange, the pointer's form,
;; <DrawPointerAtBlanking> as the first routine of the vertical blankings, and <FollowMouse> with <PointerParameters> as
;; the mouse's routine.
;; Uses: d0-d2, a0-a2
.proc StartMouse
    lea [DoNothing],a0
    move.l a0,[UserButton]
    move.l a0,[UserMotion]
    move.l #AskForPointer,[UserPointer]
    .if TOS_VERSION < $102
    move.l [IntegerInput],-[a7]
    move.l #ArrowForm,[IntegerInput]
    .else
    lea [IntegerInput],a0
    move.l [a0],-[a7]
    move.l #ArrowForm,[a0]
    .endif
    bsr.w SetPointerForm
    move.l [a7]+,[IntegerInput]
    moveq #0,d0
    move.w d0,[PointerButtons]
    move.b d0,[MouseState]
    move.b d0,[PointerIsBusy]
    .if TOS_VERSION < $104
    lea [NewPointerX],a0
    move.w d0,[a0]+
    move.w d0,[a0]+
    move.b d0,[a0]
    .else

    ; The pointer is hidden, by a byte that makes the word $0100 or more. A call that shows it all the same sets it to
    ; 0.
    move.b #1,[PointerHides]
    lea [NewPointerX],a0
    move.l [PointerX],[a0]+
    move.b #1,[a0]
    .endif
    movea.l [_vblqueue],a0
    move.l #DrawPointerAtBlanking,[a0]
    pea [FollowMouse]
    pea [PointerParameters]
    move.w #1,-[a7]
    clr.w -[a7]
    trap #14
    .if TOS_VERSION < $102
    adda.l #$C,a7
    .else
    lea [$C,a7],a7
    .endif
    DoNothing:
    rts
.endproc

;; Takes the pointer out of the vertical blankings, and switches the mouse off.
;; Uses: d0-d2, a0-a2
.proc StopMouse
    movea.l [_vblqueue],a0
    clr.l [a0]
    .if TOS_VERSION < $102
    move.l #$FFFFFFFF,-[a7]
    move.l #$FFFFFFFF,-[a7]
    .else
    moveq #-1,d0
    move.l d0,-[a7]
    move.l d0,-[a7]
    .endif
    clr.l -[a7]
    trap #14
    .if TOS_VERSION < $102
    adda.l #$C,a7
    .else
    lea [$C,a7],a7
    .endif
    rts
.endproc

.if TOS_VERSION < $104
;; Asks whether a button of the mouse has changed, pressed or let go, a key was pressed, or the mouse has moved, and
;; tells only the first of these. A button's answer is $20 for the left one and $21 for the right one.
;; Out: d0 = 0 for nothing, 1 for a button's change or a key, and 2 for a movement; <X1> and <Y1> = the pointer's place,
;;   after a movement; InputCharacter = the button or key
;; Uses: d1-d2, a0-a2
.proc AskLocator
    ; The news about the buttons in <MouseState> are taken.
    move.b [MouseState],d0
    move.b d0,d1
    andi.b #$C0,d0
    beq AskKey
    move.b d1,d0
    btst #6,d0
    beq IsRight
    move.w #$20,[InputCharacter]
    bra ButtonDone
    IsRight:
    move.w #$21,[InputCharacter]
    ButtonDone:
    andi.b #$23,d0
    move.b d0,[MouseState]
    .if TOS_VERSION < $102
    move.w #1,d0
    .else
    moveq #1,d0
    .endif
    rts

    ; The keyboard.
    AskKey:
    move.w #2,-[a7]
    move.w #BIOS_INPUT_STATUS,-[a7]
    trap #13
    tst.w d0
    bne ReadKey
    addq.l #4,a7
    bra TestMovement
    ReadKey:
    move.w #2,[a7]
    trap #13
    addq.l #4,a7
    move.l d0,d1
    swap d1
    lsl.w #8,d1
    or.w d1,d0
    move.w d0,[InputCharacter]
    moveq #1,d0
    rts

    ; The movement. A fault: D1 is <MouseState>'s only as far as the BIOS call has left it alone.
    TestMovement:
    bclr #5,d1
    beq Nothing
    move.b d1,[MouseState]
    move.w [PointerX],[X1]
    move.w [PointerY],[Y1]
    moveq #2,d0
    rts
    Nothing:
    moveq #0,d0
    rts
.endproc
.endif

;; Prepares the screen for text in the resolution that it has, and clears it. The high resolution gets the font of 16
;; lines, and the others that of 8.
;; Uses: d0-d7, a0-a5
.proc StartScreenText
    move.b [sshiftmd],d0
    .if TOS_VERSION < $102
    and.w #3,d0
    cmp.w #3,d0
    .else
    moveq #3,d1
    and.w d1,d0
    cmp.w d1,d0
    .endif
    bne SetShape
    .if TOS_VERSION < $102
    move.w #2,d0
    .else
    moveq #2,d0
    .endif
    SetShape:
    move.w d0,-[a7]
    bsr.w SetScreenShape
    .if TOS_VERSION < $102
    move.w [a7]+,d0
    .endif
    lea [Font8x8],a0
    .if TOS_VERSION >= $102
    move.w [a7]+,d0
    .endif
    cmp.w #2,d0
    bne SetFont
    lea [Font8x16],a0
    SetFont:
    bsr.w SetTextFont

    ; The text is black on white, from the first row and column on. The cursor blinks every 30 blankings, and is hidden.
    .if TOS_VERSION < $102
    move.w #$FFFF,[TextColor]
    moveq #0,d0
    .else
    clr.w d0
    .endif
    move.w d0,[TextBackColor]
    move.w d0,[CursorColumn]
    move.w d0,[CursorRow]
    move.w d0,[TextOffset]
    .if TOS_VERSION < $102
    movea.l [_v_bas_ad],a0
    move.l a0,[CursorPlace]
    move.b #1,[TextFlags]
    move.b #$1E,[BlinkCount]
    move.b #$1E,[BlinkPeriod]
    move.w #1,[CursorHides]
    move.w #$1F3F,d1
    ClearLong:
    move.l d0,[a0]+
    dbf d1,ClearLong
    .else
    move.b d0,[CursorDelay]
    not.w d0
    move.w d0,[TextColor]
    move.l [_v_bas_ad],[CursorPlace]
    moveq #1,d0
    move.b d0,[TextFlags]
    move.w d0,[CursorHides]
    moveq #30,d0
    move.b d0,[BlinkCount]
    move.b d0,[BlinkPeriod]
    .endif
    move.l #TakeAnyCharacter,[ConsoleState]
    .if TOS_VERSION < $102
    rts
    .else
    bra.w ClearPicture
    .endif
.endproc

.if TOS_VERSION >= $102

;; Prepares the VDI's lowest part to draw, with the blitter or without it.
;; In: d0 = what <SetBlitterUse> takes
.proc StartDrawing
    move.l #WithoutBlitter,[PlainRoutines]
    move.l #WithBlitter,[BlitterRoutines]
    jmp [SetBlitterUse]
.endproc

.endif

;; Sets the variables about the screen by its resolution.
;; In: d0 = the resolution, 0 to 2
;; Uses: d0, d1, a0
.proc SetScreenShape
    .if TOS_VERSION >= $102
    lsl.w #3,d0
    lea [ScreenShapes,pc,d0.w],a0
    move.w [a0]+,[ScreenPlanes]
    move.w [a0],[FormBytes]
    move.w [a0]+,[LineBytes]
    move.w [a0]+,[ScreenHeight]
    move.w [a0],[ScreenWidth]
    .else
    moveq #0,d1
    move.b [ScreenPlaneCounts,pc,d0.w],d1
    move.w d1,[ScreenPlanes]
    move.b [ScreenLineBytes,pc,d0.w],d1
    move.w d1,[FormBytes]
    move.w d1,[LineBytes]
    asl.w #1,d0
    move.w [ScreenHeights,pc,d0.w],d1
    move.w d1,[ScreenHeight]
    move.w [ScreenWidths,pc,d0.w],d1
    move.w d1,[ScreenWidth]
    .endif
    rts
.endproc

.if TOS_VERSION < $102

;; For each resolution its planes.
ScreenPlaneCounts:
    .byte 4, 2, 1

;; For each resolution the bytes of a line.
ScreenLineBytes:
    .byte 160, 160, 80

;; For each resolution its lines.
ScreenHeights:
    .dbyt 200, 200, 400

;; For each resolution the pixels of a line.
ScreenWidths:
    .dbyt 320, 640, 640

.else

;; For each resolution the planes, the bytes of a line, the lines and the pixels of a line.
ScreenShapes:
    .dbyt 4, 160, 200, 320
    .dbyt 2, 160, 200, 640
    .dbyt 1, 80, 400, 640

.endif

.if TOS_VERSION >= $104
.include "Tos.BlitterUse.asm"
.endif
