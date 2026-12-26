; retrocore: style=strict
;; The mouse's calls for programs: its mode, its position and its bounds.

;; Clears the mouse's state and turns its interrupts off: the bounds become 0 and 1023, and the position 0.
;; Out: carry = clear
;; Also: INITMOUSE (IICREF84)
.proc ResetMouse
    stz Mouse::MouseStatus
    ldx #Mouse::Y_AXIS
    ldy #1

    ;; The bounds of Y, then of X.
    ;; Also: XRLOOP (IICREF84)
    Next:
    stz Mouse::Minimum,x
    stz Mouse::MinimumHigh,x
    lda #<LAST_POSITION
    sta Mouse::Maximum,x
    lda #>LAST_POSITION
    sta Mouse::MaximumHigh,x
    ldx #0
    dey
    bpl Next
    jsr Mouse::HomeMouse
    lda #0
    ; Falls into Mouse::SetMouse.

    ;; The upper bounds after a reset.
    LAST_POSITION = 1023
.endproc

.scope Mouse continued

;; SETMOUSE: sets the mouse's mode, and the interrupts it needs.
;;
;; With the mouse on or <Mouse::MODE_MOVE_INTERRUPT>, its movement interrupts; the firmware takes these interrupts for
;; itself. Vertical blanking interrupts for <Mouse::MODE_EVERY_BLANK>; for <Mouse::MODE_MOVE_INTERRUPT> it does so only
;; once the mouse has moved. It first copies the interrupt vector to the language card (<CopyInterruptVector>).
;; In: A = the mode, 0-15
;; Out: carry = clear, or set for another mode, which changes nothing
;; Also: XSETMOU (IICREF84)
.proc SetMouse
    tax
    jsr CopyInterruptVector
    txa

    ; Bit 0: bit 0 or 1 of the mode, so the mouse's movement interrupts. Bit 2: bit 2 or 3, so vertical blanking does.
    sta LanguageCardState
    lsr a
    ora LanguageCardState
    cmp #MODE_COUNT
    bcs NoError::Return
    and #MODE_ON | MODE_BUTTON_INTERRUPT
    beq MakeSwitches
    cli

    ;; Each bit added to the lower one of its pair moves it to the upper: off becomes on.
    ;; Also: XSOFF (IICREF84)
    MakeSwitches:
    adc #SWITCHES_OFF
    ; Falls into SetInterruptSwitches.
.endproc

;; What <Mouse::SetInterruptSwitches> sets for a mouse that is off: no interrupts, and X0 and Y0 as they rise.
SWITCHES_OFF = %01010101

;; Sets the mode, and those of <InterruptSwitches> whose bits are 1, bit 7 for the last.
;; In: A = the switches, X = the mode
;; Out: carry = clear
;; Keeps: Y
;; Also: SETIOU (IICREF84)
.proc SetInterruptSwitches
    php
    sei
    stx Mode
    sta InterruptSwitchesOn
    ldx #8

    ;; Also: SILOOP (IICREF84)
    Next:
    dex
    asl a
    bcc Skip
    sta InterruptSwitches,x

    ;; Also: SINOCH (IICREF84)
    Skip:
    bne Next
    sta InterruptSwitchesOff
    plp
    ; Falls into NoError.
.endproc

;; POSMOUSE, which has nothing to do, and the end of <Mouse::SetInterruptSwitches>.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Entry:
;;   Return = only returns, with the carry as it is
;; Also: NOERROR (IICREF84)
.proc NoError
    clc

    ;; Only returns, with the carry as it is.
    ;; Also: SMINVALID (IICREF84)
    Return:
    rts
.endproc

;; HOMEMOUSE: puts the mouse at its lower bounds.
;; Out: carry = clear
;; Keeps: Y
;; Also: XMHOME (IICREF84)
.proc HomeMouse
    ldx #Y_AXIS
    bra Copy

    ;; Also: XMHLOOP (IICREF84)
    NextAxis:
    ldx #0

    ;; Copies an axis's lower bound to its position.
    ;; Also: XMH2 (IICREF84)
    Copy:
    lda Minimum,x
    sta PositionX,x
    lda MinimumHigh,x
    sta PositionXHigh,x
    dex
    bpl NextAxis
    bra ClearMouse::ClearPending
.endproc

;; CLEARMOUSE: makes the position 0.
;; Out: carry = clear
;; Keeps: A, X, Y
;; Entry:
;;   ClearPending = forgets that the mouse moved
;; Also: XMCLEAR (IICREF84)
.proc ClearMouse
    stz PositionX
    stz PositionXHigh
    stz PositionY
    stz PositionYHigh

    ;; Forgets that the mouse moved.
    ;; Out: carry = clear
    ;; Keeps: A, X, Y
    ;; Also: XMCDONE (IICREF84)
    ClearPending:
    stz Pending
    clc
    rts
.endproc

;; READMOUSE: brings <Mouse::MouseStatus> up to date with the button and the movement. The position is there at all
;; times.
;; Out: carry = clear
;; Keeps: X, Y
;; Also: XMREAD (IICREF84)
.proc ReadMouse
    lda #MOVED
    .if ROM_VERSION != $FF
    trb MouseStatus
    .endif
    and Pending
    trb Pending
    .if ROM_VERSION != $FF
    bit Mode
    bmi ProgramHandles
    .endif
    bit MouseButton
    bmi ButtonBefore
    ora #BUTTON_DOWN

    ;; Also: XRBUT (IICREF84)
    ButtonBefore:
    bit MouseStatus
    bpl Store
    ora #BUTTON_WAS_DOWN

    ;; Also: XRBUT2 (IICREF84)
    Store:
    sta MouseStatus
    clc
    rts
    .if ROM_VERSION != $FF

    ;; With <Mouse::MODE_PROGRAM_HANDLES> the program has set the button's bits, and perhaps the movement's.
    ProgramHandles:
    ora MouseStatus
    and #BUTTON_DOWN | BUTTON_WAS_DOWN | MOVED
    bra Store
    .endif
.endproc

;; CLAMPMOUSE: sets the bounds of one axis, from <Mouse::NewMinimum> and <Mouse::NewMaximum> and their high bytes. The
;; position stays, even outside them.
;; In: A = 0 for X, 1 for Y
;; Out: carry = clear, X = 0 or <Mouse::Y_AXIS>
;; Keeps: Y
;; Also: XMCLAMP (IICREF84)
.proc SetBounds
    ror a
    ror a
    and #Y_AXIS
    tax
    lda NewMinimum
    sta Minimum,x
    lda NewMinimumHigh
    sta MinimumHigh,x
    lda NewMaximum
    sta Maximum,x
    lda NewMaximumHigh
    sta MaximumHigh,x
    clc
    rts
.endproc

.if ROM_VERSION != $FF

;; SERVEMOUSE: tells the program's interrupt handler whether the mouse interrupted; what did is in <Mouse::MouseStatus>.
;; Out: carry = clear for the mouse, set for another interrupt
;; Keeps: A, X, Y
;; Also: XMTSTINT (IICREF84)
.proc ServeMouse
    pha
    clc
    lda #MODE_INTERRUPTS
    and MouseStatus
    bne Ours
    sec

    ;; Also: NOSTAT2 (IICREF84)
    Ours:
    pla
    rts
.endproc
.endif
.if ROM_VERSION = 0

    ; Unused.
    .res $C4FB - *

;; The byte at $CnFB that tells a mouse's firmware.
;;
;; At $C4FB.
Signature:
    .byte MOUSE_SIGNATURE

    ; Unused.
    .res $C500 - *
.endif

.endscope
