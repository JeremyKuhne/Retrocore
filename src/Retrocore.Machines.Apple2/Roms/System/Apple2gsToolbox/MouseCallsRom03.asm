; retrocore: style=strict
;; The Miscellaneous Tools' calls for the mouse in ROM 03 ($B0A6-$B521). They work with the built-in mouse themselves,
;; and not with a card's or slot 4's firmware as ROM 01 does. That firmware uses these calls here.

;; Makes $E1 the data bank.
.proc UseBankE1
    pea (BANK_E1 >> 8) | (BANK_E1 >> 16)
    plb
    plb
    rts
.endproc

;; ReadMouse: reads the mouse's position, status and mode into the caller's results. While the Event Manager's journal
;; runs, its driver sees them, or gives its own.
;; Out: A = 0, carry = clear
.proc ReadMouse
    ;; The first of the caller's results: the mode in the low byte and the status in the high byte.
    ModeAndStatus = $09

    ;; The caller's result for Y.
    PlaceY = $0B

    ;; The caller's result for X.
    PlaceX = $0D

    php
    sei
    phb
    jsr UseBankE1
    lda JournalFlag
    bne CheckManager
    brl ReadMouse2::ReadIt

    ;; Is the Event Manager started?
    CheckManager:
    pha
    ldx #TOOL_EM_STATUS
    jsl ToolDispatcher
    pla
    bne ReadForJournal
    brl ReadMouse2::ReadIt

    ;; Reads the mouse, and gives the driver the address of the results.
    ReadForJournal:
    pha
    pha
    pha
    ldx #TOOL_READ_MOUSE2
    jsl ToolDispatcher
    pla
    ply
    plx
    sta ModeAndStatus,s
    tya
    sta PlaceY,s
    txa
    sta PlaceX,s
    tsc
    clc
    adc #ModeAndStatus
    tax
    lda JournalFlag
    pha
    pea JOURNAL_READ_MOUSE
    pea 0
    phx
    jsl JournalDriver
    plb
    plp
    jmp FIRMWARE_BANK + Return0 & $FFFF
.endproc

;; ReadMouse2: reads the mouse as <ReadMouse> does, but without the journal. It adds the movement to the position
;; within the limits, and keeps the buttons' state.
;;
;; The mouse gives two bytes, X's movement and Y's in 7 bits with a sign. Bit 7 is clear while a button is down:
;; button 1 in the first, button 0 in the second. Without new data it uses no movement and the buttons as they were.
;; Out: A = 0, carry = clear
;; Entry:
;;   ReadIt = the same with the processor's status and the data bank pushed already, and interrupts off
.proc ReadMouse2
    ;; The caller's result for the mode.
    Mode = $09

    ;; The caller's result for the status.
    Status = $0A

    ;; The low byte of the caller's result for Y.
    LowY = $0B

    ;; Its high byte.
    HighY = $0C

    ;; The low byte of the caller's result for X.
    LowX = $0D

    ;; Its high byte.
    HighX = $0E

    php
    sei
    phb
    jsr UseBankE1

    ;; Has the mouse new data?
    ReadIt:
    sep #%00110000
    .a8
    .i8
    jsr ReadMouseData
    bcc Data
    lda a:ToolMouseStatus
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
    trb a:ToolMouseStatus
    tya
    and #%00111111
    pha
    txa
    and #%00111111
    ora 1,s
    beq Still
    lda #MOUSE_MOVED
    tsb a:ToolMouseStatus

    ;; Moves the buttons' state to the bits for the read before.
    Still:
    pla
    lda a:ToolMouseStatus
    pha
    and #MOUSE_MOVED | MOUSE_INTERRUPTS
    sta a:ToolMouseStatus
    pla
    and #MOUSE_BUTTON_0 | MOUSE_BUTTON_1
    asl a
    bcc WasButton1
    beq WasButton0
    lda #MOUSE_WAS_BUTTON_0 | MOUSE_WAS_BUTTON_1

    ;; Sets the bits in A.
    SetOld:
    tsb a:ToolMouseStatus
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
    tsb a:ToolMouseStatus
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
    ldx #255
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
    ldy #255
    bra PushY

    ;; Y's movement is not negative.
    PositiveY:
    tya
    ldy #0

    ;; Adds the movements to the positions, Y's first.
    PushY:
    phy
    pha
    lda a:ToolMouseYHigh
    sta a:ToolMouseOldHigh
    pla
    clc
    adc a:ToolMouseY
    sta a:ToolMouseY
    pla
    adc a:ToolMouseYHigh
    sta a:ToolMouseYHigh
    jsr LimitMouse::Vertical
    lda a:ToolMouseXHigh
    sta a:ToolMouseOldHigh
    pla
    clc
    adc a:ToolMouseX
    sta a:ToolMouseX
    pla
    adc a:ToolMouseXHigh
    sta a:ToolMouseXHigh
    jsr LimitMouse
    lda a:ToolMouseXHigh
    sta HighX,s
    lda a:ToolMouseX
    sta LowX,s
    lda a:ToolMouseYHigh
    sta HighY,s
    lda a:ToolMouseY
    sta LowY,s
    lda a:ToolMouseStatus
    sta Status,s
    lda a:ToolMouseMode
    sta Mode,s
    rep #%00110000
    .a16
    .i16
    plb
    plp
    jmp FIRMWARE_BANK + Return0 & $FFFF
.endproc

;; Reads the mouse's two bytes, if there are new ones.
;; Out: carry = clear when X has the first byte and Y the second, and set when there are none
.proc ReadMouseData
    .a8
    .i8
    lda a:KeyboardMouseStatus
    bpl None

    ; The carry gets the bit that says that Y's byte is next.
    ror a
    ror a
    lda a:MouseData
    tax
    bcs None
    lda a:KeyboardMouseStatus
    and #MOUSE_DATA_Y
    beq None
    lda a:MouseData
    tay
    clc
    rts

    ;; There is nothing to read, or only half of it.
    None:
    sec
    rts
.endproc
.a16
.i16

;; Keeps the new X position within its limits.
;;
;; When X's position overflows with a positive low limit and a negative high one, it goes on with the signs of Y's
;; limits.
;; In: A = the position's high byte, overflow = set when the movement overflowed, ToolMouseOldHigh = the high byte
;;   before the movement
;; Entry:
;;   Vertical = does so for the Y position
.proc LimitMouse
    .a8
    .i8
    ldy #0
    tyx
    xba
    lda a:ToolMouseX,y
    xba
    tay
    bvc NoOverflowX
    bit a:ToolMouseMode
    bra Overflow

    ;; X's position did not overflow.
    NoOverflowX:
    bit a:ToolMouseMode
    bra NoOverflow

    ;; Gets Y's position and limits.
    Vertical:
    ldy #1
    ldx #2
    xba
    lda a:ToolMouseX,y
    xba
    tay
    bvc TakeSignsY
    bit a:ToolMouseLimitsY

    ;; The position overflowed: it went up when it is negative now. The N and V flags have the limits' signs.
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
    bit a:ToolMouseLimitsY

    ;; Looks at the position's sign.
    NoOverflow:
    php
    tya
    bmi Negative
    plp
    bmi PositiveOutside
    bvc Compare
    rep #%00110000
    .a16
    .i16
    xba
    cmp a:MouseHighLimits,x
    sep #%00110000
    .a8
    .i8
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
    ldy #1

    ;; Stores it.
    StoreHigh:
    lda a:MouseHighLimits,x
    sta a:ToolMouseX,y
    lda a:MouseHighLimits + 1,x

    ;; Stores the high byte.
    StoreHighByte:
    sta a:ToolMouseXHigh,y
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
    ldy #1

    ;; Stores it.
    StoreLow:
    lda a:MouseLowLimits,x
    sta a:ToolMouseX,y
    lda a:MouseLowLimits + 1,x
    bra StoreHighByte

    ;; The limits are around 0, so only the low one matters.
    CompareLow:
    xba
    rep #%00110000
    .a16
    .i16
    cmp a:MouseLowLimits,x
    sep #%00110000
    .a8
    .i8
    bcc SetLow
    rts

    ;; Compares the position with both limits, unless its sign changed.
    Compare:
    tya
    bmi NowNegative
    lda a:ToolMouseOldHigh
    bpl CompareBoth

    ;; The position's sign changed. Without an overflow in this difference it passed 0, and takes the high limit from
    ;; a negative position and the low one from a positive position. That suits a range past $7FFF.
    SignChanged:
    sec
    txy
    beq Subtract
    ldy #1

    ;; Subtracts the high bytes.
    Subtract:
    sbc a:ToolMouseXHigh,y
    bvs CompareBoth
    bit a:ToolMouseOldHigh
    bpl SetLow
    bmi SetHigh

    ;; The position is negative now.
    NowNegative:
    lda a:ToolMouseOldHigh
    bpl SignChanged

    ;; Compares numbers without a sign.
    CompareBoth:
    txy
    beq Load
    ldy #1

    ;; The low byte is still in the other half of A.
    Load:
    lda a:ToolMouseXHigh,y
    rep #%00110000
    .a16
    .i16
    xba
    cmp a:MouseHighLimits,x
    sep #%00110000
    .a8
    .i8
    beq NotAbove
    bcs SetHigh

    ;; It is not above the high limit.
    NotAbove:
    rep #%00110000
    .a16
    .i16
    cmp a:MouseLowLimits,x
    sep #%00110000
    .a8
    .i8
    bcc SetLow
    rts
.endproc
.a16
.i16

;; InitMouse: puts the mouse at 0, with the limits 0 to 1023 for both axes. It takes the built-in mouse, whatever slot
;; the caller asks for.
;; Out: A = 0, carry = clear
.proc InitMouse
    php
    sei
    phb
    jsr UseBankE1
    lda #0
    sta a:MouseLowLimits
    sta a:MouseLowLimits + 2
    lda #DEFAULT_MOUSE_LIMIT
    sta a:MouseHighLimits
    sta a:MouseHighLimits + 2
    sep #%00110000
    .a8
    .i8
    stz a:ToolMouseX
    stz a:ToolMouseY
    stz a:ToolMouseXHigh
    stz a:ToolMouseYHigh
    lda #INTERNAL_MOUSE_SLOT
    sta MouseSlot
    jsl FIRMWARE_BANK + KeepLimitSigns
    rep #%00110000
    .a16
    .i16
    plb
    plp
    jmp FIRMWARE_BANK + Return2 & $FFFF
.endproc

;; SetMouse: sets the mouse's mode, and turns the mouse's interrupt on or off for it. The one of vertical blanking is
;; only turned on.
;; Out: A = 0, carry = clear, but A = 3 and carry = set for a mode above 15
.proc SetMouse
    ;; The caller's mode.
    NewMode = $09

    php
    sei
    phb
    jsr UseBankE1
    lda NewMode,s
    sep #%00110000
    .a8
    .i8
    tay
    and #~MOUSE_MODES & $FF
    bne BadMode
    tya
    ror a
    php
    lda #MOUSE_MODES
    trb a:ToolMouseMode
    tya
    tsb a:ToolMouseMode
    and #MOUSE_MODE_VERTICAL_BLANK
    sta a:VerticalBlankForUser
    plp
    bcc NoInterrupts
    tya
    and #MOUSE_MODE_INTERRUPTS
    beq NoInterrupts
    lda #MOUSE_INTERRUPT_ON
    tsb a:KeyboardMouseStatus
    bra SetVerticalBlank

    ;; The mouse is off or has no interrupts of its own.
    NoInterrupts:
    lda #MOUSE_INTERRUPT_ON
    trb a:KeyboardMouseStatus

    ;; The mode's bit is that of the interrupt.
    SetVerticalBlank:
    tya
    and #MOUSE_MODE_VERTICAL_BLANK
    beq Finish
    tsb a:MegaInterruptEnable

    ;; Drops what the mouse has to say.
    Finish:
    jsr ReadMouseData
    rep #%00110000
    .a16
    .i16
    plb
    plp
    jmp FIRMWARE_BANK + Return2 & $FFFF

    ;; There is no such mode. A bug of Apple's: the error should be in X, which has 3 from the call's number.
    BadMode:
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda #MOUSE_MODE_ERROR
    plb
    plp
    sec
    jmp Return2::WithError
.endproc

;; HomeMouse: moves the mouse to its low limits.
;;
;; A bug of Apple's: the two bytes of each limit change places, so that a limit of 1 moves the mouse to 256.
;; Out: A = 0, carry = clear
.proc HomeMouse
    php
    sei
    phb
    jsr UseBankE1
    sep #%00110000
    .a8
    .i8
    lda a:MouseLowLimits
    sta a:ToolMouseXHigh
    lda a:MouseLowLimits + 1
    sta a:ToolMouseX
    lda a:MouseLowLimits + 2
    sta a:ToolMouseYHigh
    lda a:MouseLowLimits + 3
    sta a:ToolMouseY
    jsr ReadMouseData
    rep #%00110000
    .a16
    .i16
    plb
    plp
    jmp FIRMWARE_BANK + Return0 & $FFFF
.endproc

;; ClearMouse: moves the mouse to 0 and clears its status.
;; Out: A = 0, carry = clear
.proc ClearMouse
    php
    sei
    phb
    jsr UseBankE1
    sep #%00110000
    .a8
    .i8
    stz a:ToolMouseX
    stz a:ToolMouseY
    stz a:ToolMouseXHigh
    stz a:ToolMouseYHigh
    stz a:ToolMouseStatus
    jsr ReadMouseData
    rep #%00110000
    .a16
    .i16
    plb
    plp
    jmp FIRMWARE_BANK + Return0 & $FFFF
.endproc

;; ClampMouse: sets the mouse's limits, and reads the mouse, so that its position is within them.
;; Out: A = 0, carry = clear
.proc ClampMouse
    ;; The caller's high limit of Y.
    HighY = $09

    ;; The caller's low limit of Y.
    LowY = $0B

    ;; The caller's high limit of X.
    HighX = $0D

    ;; The caller's low limit of X.
    LowX = $0F

    php
    sei
    phb
    jsr UseBankE1
    lda HighY,s
    sta a:MouseHighLimits + 2
    lda LowY,s
    sta a:MouseLowLimits + 2
    lda HighX,s
    sta a:MouseHighLimits
    lda LowX,s
    sta a:MouseLowLimits
    jsl FIRMWARE_BANK + KeepLimitSigns
    .a8
    .i8

    ; Three results, and a return address, as the dispatcher would push it.
    rep #%00110000
    .a16
    .i16
    pea 0
    pea 0
    pea 0
    phk
    per Back - 1
    jsl FIRMWARE_BANK + ReadMouse2

    ;; <ReadMouse2> comes back here.
    ReturnFar:
    rtl

    ;; Takes the results off.
    Back:
    pla
    pla
    pla
    plb
    plp
    jmp Return8
.endproc

;; GetMouseClamp: puts the mouse's limits in the caller's results.
;; Out: A = 0, carry = clear
.proc GetMouseClamp
    ;; The caller's result for the high limit of Y.
    HighY = $09

    ;; The caller's result for the low limit of Y.
    LowY = $0B

    ;; The caller's result for the high limit of X.
    HighX = $0D

    ;; The caller's result for the low limit of X.
    LowX = $0F

    php
    sei
    phb
    jsr UseBankE1
    lda a:MouseHighLimits + 2
    sta HighY,s
    lda a:MouseLowLimits + 2
    sta LowY,s
    lda a:MouseHighLimits
    sta HighX,s
    lda a:MouseLowLimits
    sta LowX,s
    plb
    plp
    jmp FIRMWARE_BANK + Return0 & $FFFF
.endproc

;; PosMouse: moves the mouse to a place. It doesn't look at the limits.
;; Out: A = 0, carry = clear
.proc PosMouse
    ;; The caller's Y.
    PlaceY = $09

    ;; The caller's X.
    PlaceX = $0B

    php
    sei
    phb
    jsr UseBankE1
    sep #%00110000
    .a8
    .i8
    lda PlaceX + 1,s
    sta a:ToolMouseXHigh
    lda PlaceX,s
    sta a:ToolMouseX
    lda PlaceY + 1,s
    sta a:ToolMouseYHigh
    lda PlaceY,s
    sta a:ToolMouseY
    jsr ReadMouseData
    rep #%00110000
    .a16
    .i16
    plb
    plp
    jmp FIRMWARE_BANK + Return4 & $FFFF
.endproc

;; ServeMouse: puts the mouse's status in the caller's result, with the interrupts that there are. The code also sets
;; the carry when there is none, but <Return0> clears it.
;; Out: A = 0, carry = clear
.proc ServeMouse
    ;; The caller's result.
    Status = $09

    php
    sei
    phb
    jsr UseBankE1
    sep #%00110000
    .a8
    .i8
    lda #MOUSE_INTERRUPTS
    trb a:ToolMouseStatus
    lda a:InterruptsSeen
    tay
    and #VERTICAL_BLANK_SEEN
    beq CheckMouse
    sta a:MegaInterruptsOff
    tya
    and #~VERTICAL_BLANK_SEEN & $FF
    sta a:InterruptsSeen
    lda #MOUSE_MODE_VERTICAL_BLANK

    ;; Is there an interrupt of the mouse's own?
    CheckMouse:
    tay
    tsb a:ToolMouseStatus
    bit a:KeyboardMouseStatus
    bvc PutStatus
    bpl PutStatus
    lda #MOUSE_INTERRUPTS
    tay
    tsb a:ToolMouseStatus

    ;; Puts the status in the result.
    PutStatus:
    tya
    lda a:ToolMouseStatus
    sta Status,s
    plb
    plp
    .a16
    .i16
    tya
    beq NotMouse
    clc
    bra Finish

    ;; There was none.
    NotMouse:
    sec

    ;; Ends the call.
    Finish:
    rep #%00110000
    jmp FIRMWARE_BANK + Return0 & $FFFF
.endproc

;; GetAbsClamp: puts the limits of an absolute device in the caller's results.
;; Out: A = 0, carry = clear
.proc GetAbsClamp
    ;; The caller's result for the high limit of Y.
    HighY = $07

    ;; The caller's result for the low limit of Y.
    LowY = $09

    ;; The caller's result for the high limit of X.
    HighX = $0B

    ;; The caller's result for the low limit of X.
    LowX = $0D

    lda AbsoluteLowLimits
    sta LowX,s
    lda AbsoluteLowLimits + 2
    sta LowY,s
    lda AbsoluteHighLimits
    sta HighX,s
    lda AbsoluteHighLimits + 2
    sta HighY,s
    jmp FIRMWARE_BANK + Return0 & $FFFF
.endproc

;; SetAbsClamp: sets the limits of an absolute device.
;; Out: A = 0, carry = clear
.proc SetAbsClamp
    ;; The caller's high limit of Y.
    HighY = $07

    ;; The caller's low limit of Y.
    LowY = $09

    ;; The caller's high limit of X.
    HighX = $0B

    ;; The caller's low limit of X.
    LowX = $0D

    lda LowX,s
    sta AbsoluteLowLimits
    lda LowY,s
    sta AbsoluteLowLimits + 2
    lda HighX,s
    sta AbsoluteHighLimits
    lda HighY,s
    sta AbsoluteHighLimits + 2
    jmp Return8
.endproc

;; The function $2D, which Apple's books don't have: keeps the signs of the mouse's limits, after something else has
;; set those.
;; Out: A = 0, carry = clear
.proc SignMouseLimits
    phb
    jsr UseBankE1
    sep #%00110000
    .a8
    .i8
    jsl FIRMWARE_BANK + KeepLimitSigns
    plb
    rep #%00110000
    .a16
    .i16
    jmp FIRMWARE_BANK + Return0 & $FFFF
.endproc

;; Keeps the signs of both axes' limits, and puts the limits in order.
;;
;; Limits of the same sign in the wrong order change places, but for a positive low one from $80 to $FF: that becomes
;; the negative number of 8 bits.
;; In: B = $E1
.proc KeepLimitSigns
    .a8
    .i8
    sep #%00110000
    ldx #0
    lda #LIMITS_NEGATIVE | LIMITS_AROUND_ZERO
    trb a:ToolMouseMode
    trb a:ToolMouseLimitsY
    jsr LimitSigns
    tsb a:ToolMouseMode
    jsr CompareLimits
    bcs AxisY
    bit a:ToolMouseMode
    jsl FIRMWARE_BANK + OrderLimits

    ;; Does the same for Y.
    AxisY:
    ldx #2
    jsr LimitSigns
    tsb a:ToolMouseLimitsY
    jsr CompareLimits
    bcs OrderLimits::Done
    bit a:ToolMouseLimitsY
.endproc
.a16
.i16

;; Puts an axis's limits in order, once the low one is above the high one as numbers without a sign. It leaves limits
;; around 0 as they are.
;; In: X = 0 for X, 2 for Y, negative = bit 7 of the limits' signs, overflow = bit 6
.proc OrderLimits
    .a8
    .i8
    bvs Done
    bpl Positive
    sep #%01000000

    ;; V is clear for two positive limits.
    Positive:
    rep #%00110000
    .a16
    .i16
    lda a:MouseLowLimits,x
    bvs Swap
    bit #$FF00
    bne Swap
    bit #$0080
    beq Swap
    ora #$FF00
    sta a:MouseLowLimits,x
    sep #%00110000
    .a8
    .i8
    lda #LIMITS_AROUND_ZERO
    cpx #2
    bne AxisX
    tsb a:ToolMouseLimitsY
    rtl

    ;; Keeps the new sign for X.
    AxisX:
    tsb a:ToolMouseMode
    rtl

    ;; Swaps the limits.
    Swap:
    .a16
    .i16
    tay
    lda a:MouseHighLimits,x
    sta a:MouseLowLimits,x
    tya
    sta a:MouseHighLimits,x
    sep #%00110000

    ;; Returns far.
    Done:
    .a8
    .i8
    rtl
.endproc
.a16
.i16

;; Gets the signs of an axis's limits.
;; In: X = 0 for X, 2 for Y
;; Out: A = the bits
;; Keeps: X, Y
.proc LimitSigns
    .a8
    .i8
    lda a:MouseHighLimits + 1,x
    php
    lda a:MouseLowLimits + 1,x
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
.a16
.i16

;; Compares an axis's limits as numbers without a sign.
;; In: X = 0 for X, 2 for Y
;; Out: carry = set when the high limit is not below the low one
;; Keeps: X, Y
.proc CompareLimits
    .a8
    .i8
    rep #%00110000
    .a16
    .i16
    lda a:MouseHighLimits,x
    cmp a:MouseLowLimits,x
    sep #%00110000
    .a8
    .i8
    rts
.endproc
.a16
.i16
