; retrocore: style=strict
;; The mouse firmware's work, for the calls in slot 4's ROM: positions, limits, and BASIC's input and output.
;;
;; A position and its two limits are 16-bit numbers with a sign. For each axis, two bits in slot 4's screen holes keep
;; the limits' signs: clear for two positive limits, <LIMITS_AROUND_ZERO> for a negative low one and a positive high
;; one, <LIMITS_NEGATIVE> for two negative ones, and both bits for a positive low one and a negative high one, a range
;; that goes past $7FFF.

;; Runs a mouse call: what slot 4's ROM calls far, in native mode with 8-bit registers.
;; In: X = the call's offset in <MouseCall::Calls>
.proc MouseCall
    cld
    jmp (Calls,x)

    ;; The calls: INITMOUSE's, CLAMPMOUSE's, READMOUSE's, BASIC's and HOMEMOUSE's, and in ROM 03 `SetMouseMode`.
    Calls:
.if ROM_VERSION = 3
    .word InitializeMouse
    .word ClampMouse
    .word ReadMouse
    .word MouseBasic
    .word HomeMouse
    .word SetMouseMode
.else
    .word InitializeMouse
    .word ClampMouse
    .word ReadMouse
    .word MouseBasic
    .word HomeMouse
.endif
.endproc
.if ROM_VERSION = 3

;; Turns the mouse on or off, with the Toolbox's `SetMouse`. It leaves 16-bit registers.
;; In: A = the mode
.proc SetMouseMode
    rep #%00110000
    .i16
    pha
    ldx #TOOL_SET_MOUSE
    jsl ToolDispatcher
    rtl
    .i8
.endproc
.endif

;; Takes a character that BASIC prints to slot 4, or makes the line that BASIC reads from it.
;;
;; Control-A turns the mouse on, and Control-@ off. The first call for input comes to the entry for output, with
;; <InputHook> still at the slot's first byte.
;; In: Y = X as BASIC had it
;; In: A = the character: the one to print, or the one under the cursor
;; In: carry = clear for output, set for input
;; Out: X = the line's length for input
;; Out: A = <KEY_RETURN> for input, the character for output
.proc MouseBasic
    tyx
    bcs Input
    ldy #MOUSE_SLOT_PAGE
    cpy InputHookHigh
    bne Output
    ldy InputHook
    beq Input

    ;; Handles the two characters.
    Output:
    pha
    phx
    and #%01111111
    cmp #2
    bcs Ignore
    php
    sei
    jsr SetMouse
    jsr InitMouse
    plp

    ;; Leaves the others.
    Ignore:
    plx
    pla
    bra Return

    ;; Puts the character under the cursor back. The Y that BASIC had, the cursor's column, is on the stack.
    Input:
    xba
    lda 7,s
    tay
    xba
    sta (TextBase),y
    ldy #MOUSE_INPUT_ENTRY
    sty InputHook

    ; Writes the two positions and the button.
    php
    sei
    jsl FIRMWARE_BANK + ReadMouse
    lda MouseX
    ldx MouseXHigh
    ldy #LINE_X_END
    jsr WriteNumber
    lda MouseY
    ldx MouseYHigh
    ldy #LINE_Y_END
    jsr WriteNumber

    ; The button's number is negative once a key has been pressed.
    lda Keyboard
    asl a
    php
    lda MouseStatus
    rol a
    rol a
    rol a
    and #%00000011
    eor #%00000011
    inc a
    plp
    ldx #0
    ldy #LINE_BUTTON_END
    jsr WriteNumber::Signed
    lda #KEY_RETURN
    sta InputBuffer + LINE_BUTTON_END + 1
    ldx #LINE_BUTTON_END + 1
    plp

    ;; Returns far.
    Return:
    rtl
.endproc

;; Moves the mouse to its low limits.
.proc HomeMouse
    ldx #4

    ;; Pushes the limits' bytes, X's low byte last.
    NextByte:
    lda l:MouseLowLimits - 1,x
    pha
    dex
    bne NextByte

    ;; Pulls a position: X's with X at 0, then Y's with X at $80.
    Pull:
    pla
    sta MouseX,x
    pla
    sta MouseXHigh,x
    txa
.if ROM_VERSION = 3
    bmi Home
.else
    bmi MouseBasic::Return
.endif
    ldx #MouseY - MouseX
    bra Pull
.if ROM_VERSION = 3

    ;; Has the Toolbox's <HomeMouse> do it too.
    Home:
    rep #%00110000
    .i16
    ldx #TOOL_HOME_MOUSE
    jsl ToolDispatcher
    sep #%00110000
    .i8
    rtl
.endif
.endproc

.if ROM_VERSION = 3
;; Reads the mouse's movement into its positions and status, with the Toolbox's <ReadMouse>: gives it what slot 4's
;; screen holes have, and puts there what it returns.
;; Out: carry = clear
.proc ReadMouse
    php
    sei
    lda MouseLimitsX
    sta ToolMouseMode
    lda MouseStatus
    sta ToolMouseStatus
    lda MouseY
    sta ToolMouseY
    lda MouseYHigh
    sta ToolMouseYHigh
    lda MouseX
    sta ToolMouseX
    lda MouseXHigh
    sta ToolMouseXHigh
    rep #%00110000
    .a16
    .i16

    ; Three words come back: the mode and the status, then Y, then X.
    pha
    pha
    pha
    ldx #TOOL_READ_MOUSE
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    pla
    sta MouseLimitsX
    pla
    sta MouseStatus
    pla
    sta MouseY
    pla
    sta MouseYHigh
    pla
    sta MouseX
    pla
    sta MouseXHigh
    plp
    clc
    rtl
.endproc

;; Starts the mouse, with the Toolbox's <InitMouse>, for slot 4.
.proc InitializeMouse
    rep #%00110000
    .a16
    .i16
    lda #MOUSE_SLOT_PAGE & $0F
    pha
    ldx #TOOL_INIT_MOUSE
    jsl ToolDispatcher
    sep #%00110000
    .a8
    .i8
    rtl
.endproc

;; Takes new limits for an axis from <ClampLow> and <ClampHigh>, with the Toolbox's <ClampMouse>, which gets the other
;; axis's limits as they were.
;; In: A = 0 for X, 1 for Y
.proc ClampMouse
    pha
    lda MouseLimitsX
    sta ToolMouseMode
    lda MouseLimitsY
    sta ToolMouseLimitsY
    pla
    and #%00000001
    tax
    bne AxisY

    ; X's new limits, then Y's.
    lda ClampLowHigh
    pha
    lda ClampLow
    pha
    lda ClampHighHigh
    pha
    lda ClampHigh
    pha
    rep #%00110000
    .a16
    lda l:MouseLowLimits + 2
    pha
    lda l:MouseHighLimits + 2
    pha
    bra Call

    ;; X's limits, then Y's new ones.
    AxisY:
    rep #%00110000
    lda l:MouseLowLimits
    pha
    lda l:MouseHighLimits
    pha
    sep #%00110000
    .a8
    lda ClampLowHigh
    pha
    lda ClampLow
    pha
    lda ClampHighHigh
    pha
    lda ClampHigh
    pha

    ;; Calls it, and takes the limits' signs.
    Call:
    rep #%00110000
    .i16
    ldx #TOOL_CLAMP_MOUSE
    jsl ToolDispatcher
    sep #%00110000
    .i8
    lda ToolMouseMode
    sta MouseLimitsX
    lda ToolMouseLimitsY
    sta MouseLimitsY
    rtl
.endproc
.else
;; Reads the mouse's movement, adds it to the position within the limits, and keeps the buttons' state.
;;
;; The mouse gives two bytes, X's movement and Y's in 7 bits with a sign. Bit 7 is clear while a button is down: button
;; 1 in the first, button 0 in the second. Without new data it uses no movement and the buttons as they were.
;; Out: carry = clear
.proc ReadMouse
    php
    sei
    jsr ReadMouseData
    bcc Data
    lda MouseStatus
    eor #MOUSE_BUTTON_0 | MOUSE_BUTTON_1
    tax
    and #MOUSE_BUTTON_0
    tay
    txa
    and #MOUSE_BUTTON_1
    asl a
    asl a
    asl a
    tax

    ;; X has the first byte and Y the second.
    Data:
    lda #MOUSE_MOVED
    trb MouseStatus
    tya
    and #%00111111
    pha
    txa
    and #%00111111
    ora 1,s
    beq Still
    lda #MOUSE_MOVED
    tsb MouseStatus

    ;; Moves the buttons' state to the bits for the read before.
    Still:
    pla
    lda MouseStatus
    pha
    and #MOUSE_MOVED | MOUSE_INTERRUPTS
    sta MouseStatus
    pla
    and #MOUSE_BUTTON_0 | MOUSE_BUTTON_1
    asl a
    bcc WasButton1
    beq WasButton0
    lda #MOUSE_WAS_BUTTON_0 | MOUSE_WAS_BUTTON_1

    ;; Sets the bits in A.
    SetOld:
    tsb MouseStatus
    bra Buttons

    ;; Button 0 was up.
    WasButton1:
    beq Buttons
    lda #MOUSE_WAS_BUTTON_1
    bra SetOld

    ;; Only button 0 was down.
    WasButton0:
    lda #MOUSE_WAS_BUTTON_0
    bra SetOld

    ;; Sets the buttons' state now.
    Buttons:
    tya
    rol a
    txa
    bcs Button0Up
    bmi OnlyButton0
    lda #MOUSE_BUTTON_0 | MOUSE_BUTTON_1

    ;; Sets the bits in A.
    SetNew:
    tsb MouseStatus
    bra Move

    ;; Button 0 is up.
    Button0Up:
    bmi Move
    lda #MOUSE_BUTTON_1
    bra SetNew

    ;; Only button 0 is down.
    OnlyButton0:
    lda #MOUSE_BUTTON_0
    bra SetNew

    ;; Makes the movements 16 bits, and pushes them.
    Move:
    txa
    and #%01111111
    tax
    asl a
    bpl PositiveX
    txa
    ora #%10000000
    ldx #$FF
    bra PushX

    ;; X's movement is not negative.
    PositiveX:
    txa
    ldx #0

    ;; Pushes X's movement, and does the same for Y's.
    PushX:
    phx
    pha
    tya
    and #%01111111
    tay
    asl a
    bpl PositiveY
    tya
    ora #%10000000
    ldy #$FF
    bra PushY

    ;; Y's movement is not negative.
    PositiveY:
    tya
    ldy #0

    ;; Adds the movements to the positions, Y's first.
    PushY:
    phy
    pha
    lda MouseYHigh
    sta MouseOldHigh
    pla
    clc
    adc MouseY
    sta MouseY
    pla
    adc MouseYHigh
    sta MouseYHigh
    jsr LimitMouse::Vertical
    lda MouseXHigh
    sta MouseOldHigh
    pla
    clc
    adc MouseX
    sta MouseX
    pla
    adc MouseXHigh
    sta MouseXHigh
    jsr LimitMouse
    plp
    clc
    rtl
.endproc

;; Makes the limits 0 to 1023 for both axes.
.proc InitializeMouse
    rep #%00110000
    .a16
    lda #0
    sta l:MouseLowLimits
    sta l:MouseLowLimits + 2
    lda #DEFAULT_MOUSE_LIMIT
    sta l:MouseHighLimits
    sta l:MouseHighLimits + 2
    sep #%00110000
    .a8
    bra ClampMouse::KeepSigns
.endproc

;; Takes new limits for an axis from <ClampLow> and <ClampHigh>. Limits of the same sign in the wrong order change
;; places, but for a positive low one from $80 to $FF: that becomes the negative number of 8 bits.
;; In: A = 0 for X, 1 for Y
;; Entry:
;;   KeepSigns = only keeps the signs of both axes' limits, and puts those in order
.proc ClampMouse
    and #%00000001
    tax
    beq Store
    inx

    ;; Stores the limits.
    Store:
    lda ClampLow
    sta l:MouseLowLimits,x
    lda ClampLowHigh
    sta l:MouseLowLimits + 1,x
    lda ClampHigh
    sta l:MouseHighLimits,x
    lda ClampHighHigh
    sta l:MouseHighLimits + 1,x

    KeepSigns:
    ldx #0
    lda #LIMITS_NEGATIVE | LIMITS_AROUND_ZERO
    trb MouseLimitsX
    trb MouseLimitsY
    jsr LimitSigns
    tsb MouseLimitsX
    jsr CompareLimits
    bcs AxisY
    bit MouseLimitsX
    jsl FIRMWARE_BANK + OrderLimits

    ;; Does the same for Y.
    AxisY:
    ldx #2
    jsr LimitSigns
    tsb MouseLimitsY
    jsr CompareLimits
    bcs OrderLimits::Done
    bit MouseLimitsY

    ; Falls into OrderLimits.
.endproc

;; Puts an axis's limits in order, once the low one is above the high one as numbers without a sign. It leaves limits
;; around 0 as they are.
;; In: X = 0 for X, 2 for Y
;; In: negative = bit 7 of the limits' signs, overflow = bit 6
.proc OrderLimits
    bvs Done
    bpl Positive
    sep #%01000000

    ;; V is clear for two positive limits.
    Positive:
    rep #%00110000
    .a16
    .i16
    lda l:MouseLowLimits,x
    bvs Swap
    bit #$FF00
    bne Swap
    bit #$0080
    beq Swap
    ora #$FF00
    sta l:MouseLowLimits,x
    sep #%00110000
    .a8
    .i8
    lda #LIMITS_AROUND_ZERO
    cpx #2
    bne AxisX
    tsb MouseLimitsY
    rtl

    ;; Keeps the new sign for X.
    AxisX:
    tsb MouseLimitsX
    rtl

    ;; Swaps the limits.
    Swap:
    .a16
    .i16
    tay
    lda l:MouseHighLimits,x
    sta l:MouseLowLimits,x
    tya
    sta l:MouseHighLimits,x
    sep #%00110000
    .a8
    .i8

    ;; Returns far.
    Done:
    rtl
.endproc

;; Gets the signs of an axis's limits.
;; In: X = 0 for X, 2 for Y
;; Out: A = the bits
;; Keeps: X, Y
.proc LimitSigns
    lda l:MouseHighLimits + 1,x
    php
    lda l:MouseLowLimits + 1,x
    bmi NegativeLow
    plp
    bmi NegativeHigh
    lda #0
    rts

    ;; Only the high limit is negative.
    NegativeHigh:
    lda #LIMITS_NEGATIVE | LIMITS_AROUND_ZERO
    rts

    ;; The low limit is negative.
    NegativeLow:
    plp
    bmi BothNegative
    lda #LIMITS_AROUND_ZERO
    rts

    ;; Both are.
    BothNegative:
    lda #LIMITS_NEGATIVE
    rts
.endproc

;; Compares an axis's limits as numbers without a sign.
;; In: X = 0 for X, 2 for Y
;; Out: carry = set when the high limit is not below the low one
;; Keeps: X, Y
.proc CompareLimits
    rep #%00110000
    .a16
    lda l:MouseHighLimits,x
    cmp l:MouseLowLimits,x
    sep #%00110000
    .a8
    rts
.endproc

;; Keeps the new X position within its limits.
;;
;; When X's position overflows with a positive low limit and a negative high one, it goes on with the signs of Y's
;; limits.
;; In: A = the position's high byte
;; In: overflow = set when the movement overflowed
;; In: MouseOldHigh = the high byte before the movement
;; Entry:
;;   Vertical = does so for the Y position
.proc LimitMouse
    ldy #0
    tyx
    xba
    lda MouseX,y
    xba
    tay
    bvc NoOverflowX
    bit MouseLimitsX
    bra Overflow

    ;; X's position did not overflow.
    NoOverflowX:
    bit MouseLimitsX
    bra NoOverflow

    Vertical:
    ldy #MouseY - MouseX
    ldx #2
    xba
    lda MouseX,y
    xba
    tay
    bvc TakeSignsY
    bit MouseLimitsY

    ;; The position overflowed: it went up when it is negative now. The N and V flags have
    ;; the limits' signs.
    Overflow:
    bmi NegativeHigh
    bvc SetHigh
    tya
    bmi SetHigh
    bpl SetLow

    ;; The high limit is negative. With a negative low limit too, the position can only have gone down.
    NegativeHigh:
    bvc SetLow

    ;; Takes the signs of Y's limits, for a Y position or an overflow within a range past $7FFF.
    TakeSignsY:
    bit MouseLimitsY

    ;; Looks at the position's sign.
    NoOverflow:
    php
    tya
    bmi Negative
    plp
    bmi PositiveOutside
    bvc Compare

    ; The limits are around 0, so only the high one matters.
    rep #%00110000
    .a16
    xba
    cmp l:MouseHighLimits,x
    sep #%00110000
    .a8
    beq Inside
    bcs SetHigh

    ;; The position is within the limits.
    Inside:
    rts

    ;; The high limit is negative and the position is not.
    PositiveOutside:
    bvs Compare

    ;; Makes the position the high limit.
    SetHigh:
    txy
    beq StoreHigh
    ldy #MouseY - MouseX

    ;; Stores it.
    StoreHigh:
    lda l:MouseHighLimits,x
    sta MouseX,y
    lda l:MouseHighLimits + 1,x

    ;; Stores the high byte.
    StoreHighByte:
    sta MouseXHigh,y
    rts

    ;; The position is negative.
    Negative:
    plp
    bmi Compare
    bvs CompareLow

    ;; Makes the position the low limit.
    SetLow:
    txy
    beq StoreLow
    ldy #MouseY - MouseX

    ;; Stores it.
    StoreLow:
    lda l:MouseLowLimits,x
    sta MouseX,y
    lda l:MouseLowLimits + 1,x
    bra StoreHighByte

    ;; The limits are around 0, so only the low one matters.
    CompareLow:
    xba
    rep #%00110000
    .a16
    cmp l:MouseLowLimits,x
    sep #%00110000
    .a8
    bcc SetLow
    rts

    ;; Compares the position with both limits, unless its sign changed.
    Compare:
    tya
    bmi NowNegative
.if ROM_VERSION = 0
    bit MouseOldHigh
.else
    lda MouseOldHigh
.endif
    bpl CompareBoth

    ;; The position's sign changed. Without an overflow in this difference it passed 0, and takes the high limit
    ;; from a negative position and the low one from a positive position. That suits a range past $7FFF.
    SignChanged:
    sec
    txy
    beq Subtract
    ldy #MouseY - MouseX

    ;; Subtracts the high bytes.
    Subtract:
    sbc MouseXHigh,y
    bvs CompareBoth
    bit MouseOldHigh
    bpl SetLow
    bmi SetHigh

    ;; The position is negative now.
    NowNegative:
.if ROM_VERSION = 0
    bit MouseOldHigh
.else
    lda MouseOldHigh
.endif
    bpl SignChanged

    ;; Compares numbers without a sign.
    CompareBoth:
.if ROM_VERSION != 0
    txy
    beq Load
    ldy #MouseY - MouseX

    ;; The low byte is still in the other half of A.
    Load:
    lda MouseXHigh,y
.endif
    rep #%00110000
    .a16
    xba
    cmp l:MouseHighLimits,x
    sep #%00110000
    .a8
    beq NotAbove
    bcs SetHigh

    ;; It is not above the high limit.
    NotAbove:
    rep #%00110000
    .a16
    cmp l:MouseLowLimits,x
    sep #%00110000
    .a8
    bcc SetLow
    rts
.endproc
.endif

;; Writes a number with its sign, five digits or two, and a comma after it to the input line, for BASIC.
;; In: A = the number's low byte
;; In: X = the number's high byte
;; In: Y = the last digit's place in <InputBuffer>
;; Entry:
;;   Signed = the number is not negative; carry = set to write it with a minus
.proc WriteNumber
    cpx #$80
    bcc Signed
    eor #$FF
    adc #0
    pha
    txa
    eor #$FF
    adc #0
    tax
    pla
    sec

    Signed:
    sta LineNumberLow
    stx LineNumberHigh
    lda #'+'
    bcc Sign
    lda #'-'

    ;; Keeps the sign until the digits are there.
    Sign:
    pha
    lda #','
    sta InputBuffer + 1,y
    jsr WriteDigits
    pla
    sta InputBuffer,y
    rts
.endproc

;; Writes a number's digits, the last first, down to the place of the number's sign.
;; In: LineNumberLow/LineNumberHigh = the number
;; In: Y = the last digit's place in <InputBuffer>
;; Out: Y = the sign's place
.proc WriteDigits
    ldx #17
    lda #0
    clc

    ;; Divides by 10, a bit at a time: A has the remainder, and the number becomes the quotient.
    NextBit:
    rol a
    cmp #10
    bcc Below
    sbc #10

    ;; The carry is the quotient's bit.
    Below:
    rol LineNumberLow
    rol LineNumberHigh
    dex
    bne NextBit
    ora #'0'
    sta InputBuffer,y
    dey
    beq Done
    cpy #LINE_X_END + 2
    beq Done
    cpy #LINE_Y_END + 2
    bne WriteDigits

    ;; It is at the sign.
    Done:
    rts
.endproc
