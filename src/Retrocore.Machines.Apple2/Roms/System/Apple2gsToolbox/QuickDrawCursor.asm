; retrocore: style=strict
;; The cursor of the super high-resolution screen ($3BBD-$4249). Its routines have the second page of the work area as
;; their direct page. The cursor saves the pixels under it.

;; Makes the cursor's memory, takes the scan line's interrupt, and sets the arrow.
;; Out: A = 0 or the error, carry = set for an error
.proc StartCursor
    tdc
    tax
    phd
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
.if ROM_VERSION = 0
    PushRoom
    pea 0
    pea 1024
    lda l:QuickDrawOwner,x
    pha
    pea ATTRIBUTE_LOCKED
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HaveMemory
    plx
    plx
    jmp Failed

    ;; Has the memory.
    HaveMemory:
    pla
    sta CursorHandle
    pla
    sta CursorHandle + 2
.else
    lda l:QuickDrawOwner,x
    tax
    lda #1024
    ldy #ATTRIBUTE_LOCKED
    jsr MakeHandle
    bcc HaveMemory
    jmp Failed

    ;; Has the memory.
    HaveMemory:
    stx CursorHandle
    sty CursorHandle + 2
.endif
    ldy #2
    lda [CursorHandle],y
    sta CursorData + 2
    lda [CursorHandle]
    sta CursorData
    jsr SetArrow
    bcs Failed

.if ROM_VERSION != 0
    ; The program's handler of the scan line's interrupt.
    pha
    pha
    pea VECTOR_SCAN_LINE
    ldx #TOOL_GET_VECTOR
    jsl ToolDispatcher
    pla
    sta KeptCursorVector
    pla
    sta KeptCursorVector + 2
.endif
    pea VECTOR_CURSOR
    pea FIRMWARE_BANK >> 16
    pea MoveCursorAtInterrupt
    ldx #TOOL_SET_VECTOR
    jsl ToolDispatcher
    pea VECTOR_SCAN_LINE
    pea FIRMWARE_BANK >> 16
    pea ScanLineInterrupt
    ldx #TOOL_SET_VECTOR
    jsl ToolDispatcher
    pea SOURCE_SCAN_LINE_ON
    ldx #TOOL_INT_SOURCE
    jsl ToolDispatcher
    lda #$8000
    sta CursorInterrupts
    pld
    lda #0
    clc
    rtl

    ;; Gives the error.
    Failed:
    pld
    rtl
.endproc

;; Hides the cursor, and gives it the arrow for the screen's mode.
;; Out: A = 0 or the error, carry = set for an error
.proc SetArrow
    tdc
    sec
    sbc #$0100
    tax
    lda l:MasterScb,x
    sta CursorScb
    stz CursorObscured
    lda #$FFFF
    sta CursorLevel
.if ROM_VERSION = 0

    ; A bug of Apple's: any bit counts as that of 640 pixels a line.
    lda CursorScb
    bne Wide
.else
    bit CursorScb - 1
    bmi Wide
.endif
    pea FIRMWARE_BANK >> 16
    pea ArrowCursor320
    bra SetIt

    ;; The arrow for 640 pixels a line.
    Wide:
    pea FIRMWARE_BANK >> 16
    pea ArrowCursor640

    ;; Sets it.
    SetIt:
    ldx #TOOL_SET_CURSOR
    jsl ToolDispatcher
    rts
.endproc

;; InitCursor: gives the cursor the arrow, and shows it.
;; Out: A = 0 or the error, carry = set for an error
.proc InitCursor
    StartCursorCall 0

    ; An interrupt would move the cursor.
    php
    sei
    ldx #TOOL_HIDE_CURSOR
    jsl ToolDispatcher
    jsr SetArrow
    bcs Failed
    ldx #TOOL_SHOW_CURSOR
    jsl ToolDispatcher
    plp
    jmp ReturnBusy0::PullPage

    ;; Gives the error.
    Failed:
    plp
    tax
    jmp ReturnBusy0::PullPageWithError
.endproc

;; Locks the cursor's memory.
;; Out: CursorData = its address
.proc LockCursorData
    ldy #HandleAttributes
    lda [CursorHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [CursorHandle],y
    lda [CursorHandle]
    sta CursorData
    ldy #2
    lda [CursorHandle],y
    sta CursorData + 2
    rts
.endproc

;; Unlocks the cursor's memory.
.proc UnlockCursorData
    ldy #HandleAttributes
    lda [CursorHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [CursorHandle],y
    rts
.endproc

;; Ends the scan line's interrupts, disposes of the cursor's memory, and after ROM 00 gives the program its handler
;; back.
.proc StopCursor
    phd
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    pea SOURCE_SCAN_LINE_OFF
    ldx #TOOL_INT_SOURCE
    jsl ToolDispatcher
    stz CursorInterrupts
    pei (CursorHandle + 2)
    pei (CursorHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
.if ROM_VERSION != 0
    pea VECTOR_SCAN_LINE
    lda KeptCursorVector + 2
    pha
    lda KeptCursorVector
    pha
    ldx #TOOL_SET_VECTOR
    jsl ToolDispatcher
.endif
    pld
    rts
.endproc

;; Makes the cursor's image and mask for the other places of its left pixel in a word.
.proc MakeShiftedCursors
    ldx #0
    bit CursorScb - 1
    bmi Wide

    ;; A pixel has four bits: three shifts.
    Narrow:
    lda #8
    sta ShiftBits

    ;; Makes an image and a mask.
    NextNarrow:
    jsr MakeShiftedCursor
    lda ShiftBits
    clc
    adc #8
    sta ShiftBits
    cpx #3 * 8
    bcc NextNarrow
    rts

    ;; A pixel has two bits: seven shifts.
    Wide:
    lda #4
    sta ShiftBits

    ;; Makes an image and a mask.
    NextWide:
    jsr MakeShiftedCursor
    lda ShiftBits
    clc
    adc #4
    sta ShiftBits
    cpx #7 * 8
    bcc NextWide
    rts
.endproc

;; Makes the mask and the image for a shift.
;; In: X = the offset of the shift's addresses less eight, ShiftBits = twice the bits
;; Out: X = the offset of the next one
.proc MakeShiftedCursor
    lda CursorImages + 4
    sta ShiftSource
    lda CursorImages + 6
    sta ShiftSource + 2
    lda CursorImages + 12,x
    sta ShiftTarget
    lda CursorImages + 14,x
    sta ShiftTarget + 2
    phx
    jsr ShiftCursor
    plx
    lda CursorImages
    sta ShiftSource
    lda CursorImages + 2
    sta ShiftSource + 2
    lda CursorImages + 8,x
    sta ShiftTarget
    lda CursorImages + 10,x
    sta ShiftTarget + 2
    phx
    jsr ShiftCursor
    plx
    txa
    clc
    adc #8
    tax
    rts
.endproc

;; Shifts an image or a mask of the cursor to the right.
;; In: ShiftSource = the address of the image, ShiftTarget = the address for the shifted one
.proc ShiftCursor
    lda CursorHeight
    sta CursorLinesLeft

    ;; Shifts a line.
    NextLine:
    lda CursorWords
    dec a
    sta CursorWordsLeft
    stz Carry
    ldy #0

    ;; Shifts a word.
    NextWord:
    lda [ShiftSource],y
    sta ShiftWordBits
    ldx ShiftBits
    jsl FIRMWARE_BANK + ShiftCarryBy
    sta NextCarry
    lda ShiftWordBits
    ldx ShiftBits
    jsl FIRMWARE_BANK + ShiftWordBy
    ora Carry
    sta [ShiftTarget],y
    lda NextCarry
    sta Carry
    iny
    iny
    dec CursorWordsLeft
    bpl NextWord
    lda CursorWords
    asl a
    tax
    clc
    adc ShiftSource
    sta ShiftSource
    txa
    clc
    adc ShiftTarget
    sta ShiftTarget
    dec CursorLinesLeft
    bpl NextLine
    rts
.endproc

;; SetCursor: gives the cursor an image, a mask and a hot spot of the caller's, and makes its shifted copies.
;; Out: A = 0 or the error, carry = set for an error
.proc SetCursor
    ;; The address of the cursor's record.
    NewCursor = $09

    StartCursorCall 4
    php
    sei
    bit CursorLevel
    bmi MakeRoom
    bit CursorObscured
    bmi MakeRoom
    CallTakeCursorAway

    ;; Gives the memory the size for this cursor.
    MakeRoom:
    jsr FindCursorSize
    pha
    jsr UnlockCursorData
    lda 1,s
    asl a
    asl a
    asl a
    bit CursorScb - 1
    bpl HaveCount
    asl a

    ;; The size of one image times 7 for 320 pixels, and times 15 for 640. The place for the screen's pixels is one of
    ;; them.
    HaveCount:
    sec
    sbc 1,s
    pea 0
    pha
    pei (CursorHandle + 2)
    pei (CursorHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc HaveMemory
    pha
    jsr LockCursorData
    bit CursorLevel
    bmi Failed
    bit CursorObscured
    bmi Failed
    CallPutCursor

    ;; Gives the error. The cursor stays as it was.
    Failed:
    plx
    pla
    plp
    jmp ReturnBusy4::PullPageWithError

    ;; Copies the record's head.
    HaveMemory:
    jsr LockCursorData
    plx
    lda NewCursor + 1,s
    sta CursorRecord
    lda NewCursor + 2 + 1,s
    sta CursorRecord + 2
    lda [CursorRecord]
    sta CursorHeight
    ldy #2
    lda [CursorRecord],y
    sta CursorWords
    lda CursorRecord
    clc
    adc #4
    sta CursorImages
    lda CursorRecord + 2
    sta CursorImages + 2
    txa
    sta CursorSize
    sec
    sbc CursorHeight
    sec
    sbc CursorHeight
    tay
    clc
    adc CursorImages
    sta CursorImages + 4
    lda CursorImages + 2
    sta CursorImages + 6
    lda [CursorImages + 4],y

    ; The hot spot follows the mask.
    sta HotLine
    iny
    iny
    lda [CursorImages + 4],y
    sta HotColumn
    lda CursorData
    clc
    adc CursorSize
    sta CursorImages + 8
    lda CursorData + 2
    adc #0
    sta CursorImages + 10
    ldx #0

    ;; Finds the addresses of the shifted images and masks.
    NextAddress:
    lda CursorImages + 8,x
    clc
    adc CursorSize
    sta CursorImages + 12,x
    lda CursorImages + 10,x
    adc #0
    sta CursorImages + 14,x
    inx
    inx
    inx
    inx
    cpx #$34
    bcc NextAddress
    jsr MakeShiftedCursors
    bit CursorLevel
    bmi Done
    bit CursorObscured
    bmi Done
    CallPutCursor

    ;; Ends the call.
    Done:
    plp
    jmp ReturnBusy4::PullPage
.endproc

;; Finds the size of the caller's cursor, with a word more for each line, for the pixels under it.
;; In: 12,s = the address of the cursor's record, a long
;; Out: A = the size
.proc FindCursorSize
    ;; The address of the cursor's record.
    NewCursor = $0E

    phd
    tsc
    tcd
    pea 0
    pea 0
    lda [NewCursor]
    pha
    ldy #2
    lda [NewCursor],y
    inc a
    asl a
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    plx
    pld
    rts
.endproc

;; GetCursorAdr: gives the address of the cursor's record.
;; Out: A = 0, carry = clear
.proc GetCursorAdr
    ;; The address.
    Result = $09

    StartCursorCall 0
    lda CursorRecord
    sta Result,s
    lda CursorRecord + 2
    sta Result + 2,s
    jmp ReturnBusy0::PullPage
.endproc

;; ShowCursor: raises the cursor's level by one, up to 0, and draws the cursor at 0. After ROM 00 it ends
;; <ObscureCursor> too.
;; Out: A = 0, carry = clear
.proc ShowCursor
    StartCursorCall 0
    php
    sei
.if ROM_VERSION != 0
    bit CursorObscured
    bpl RaiseLevel

    ; The cursor was only obscured: the level counts from one less.
    stz CursorObscured
    lda CursorLevel
    bmi RaiseLevel
    dec CursorLevel
.endif

    ;; Raises the level.
    RaiseLevel:
    inc CursorLevel
    bmi Done
    lda CursorLevel
    bne AtZero
    CallPutCursor

    ;; The level is 0 at most.
    AtZero:
    stz CursorLevel

    ;; Ends the call.
    Done:
    plp
    jmp ReturnBusy0::PullPage
.endproc

;; HideCursor: lowers the cursor's level by one, and takes the cursor from the screen.
;; Out: A = 0, carry = clear
.proc HideCursor
    StartCursorCall 0
    php
    sei
    lda CursorLevel
    bmi LowerLevel
.if ROM_VERSION != 0
    bit CursorObscured
    bmi LowerLevel
.endif
    CallTakeCursorAway

    ;; Lowers the level.
    LowerLevel:
    dec CursorLevel
    plp
    jmp ReturnBusy0::PullPage
.endproc

;; ObscureCursor: takes the cursor from the screen until it moves.
;; Out: A = 0, carry = clear
.proc ObscureCursor
    StartCursorCall 0
    php
    sei
    lda CursorLevel
    bmi SetFlag
    lda CursorObscured
    bmi SetFlag
    CallTakeCursorAway

    ;; Sets the flag.
    SetFlag:
    lda #$8000
    sta CursorObscured
    plp
    jmp ReturnBusy0::PullPage
.endproc

;; Takes the cursor from the screen when the drawing will touch it, and has interrupts leave it alone, through
;; <ShieldCursorVector>.
;; Out: ShieldState = what <UnshieldCursor> has to do
.proc ShieldCursor
.if ROM_VERSION = 3
    ldx #QUICKDRAW_PAGE_1
    lda #$8000
    sta <ShieldState,x
    bit <CursorLevel,x
    bmi Return
    bit <CursorObscured,x
    bmi Return

    ; Only the screen has a cursor. Its copy in bank $01 counts as the screen.
    lda PortImage
    cmp #Screen & $FFFF
    bne Return
    lda PortImage + 1
    and #$FFF
    cmp #(Screen >> 8) & $FFF
    bne Return
    lda DrawTop
    sec
    sbc BoundsTop
    cmp <BoxTop,x
    bpl HaveTop
    lda <BoxTop,x

    ;; The top of what both share.
    HaveTop:
    sta <SharedTop,x
    lda DrawBottom
    sec
    sbc BoundsTop
    cmp <BoxBottom,x
    bmi HaveBottom
    lda <BoxBottom,x

    ;; The line below. Do they share any?
    HaveBottom:
    cmp <SharedTop,x
    bmi Return
    lda DrawLeft
    sec
    sbc BoundsLeft
    cmp <BoxLeft,x
    bpl HaveLeft
    lda <BoxLeft,x

    ;; The left edge, in the same place.
    HaveLeft:
    sta <SharedTop,x
    lda DrawRight
    sec
    sbc BoundsLeft
    cmp <BoxRight,x
    bmi HaveRight
    lda <BoxRight,x

    ;; The column right of it. Do they share any?
    HaveRight:
    cmp <SharedTop,x
    bmi Return
    phd
    tdc
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    CallTakeCursorAway
    lda #$4000
    tsb ShieldState

    ; Nothing uses this.
    ldx #QUICKDRAW_PAGE_1
    pld

    ;; Has the cursor out of the way.
    Return:
.else
    phd
    tdc
    tax
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    phb
    pea 0
    plb
    plb
    stz ShieldState
    bit CursorLevel
    bmi Done
    bit CursorObscured
    bmi Done

    ; Only the screen has a cursor.
    lda a:14,x
    cmp #Screen & $FFFF
    bne Done
.if ROM_VERSION = 0
    lda a:PortImage + 2,x
    cmp #Screen >> 16
.else
    lda a:PortImage + 1,x
    cmp #Screen >> 8
.endif
    bne Done
    lda #$8000
    tsb ShieldState
    lda a:0,x
    sec
    sbc a:20,x
    cmp BoxTop
    bpl HaveTop
    lda BoxTop

    ;; The top of what both share.
    HaveTop:
    sta SharedTop
    lda a:2,x
    sec
    sbc a:22,x
    cmp BoxLeft
    bpl HaveLeft
    lda BoxLeft

    ;; The left edge.
    HaveLeft:
    sta SharedLeft
    lda a:4,x
    sec
    sbc a:20,x
    cmp BoxBottom
    bmi HaveBottom
    lda BoxBottom

    ;; The line below.
    HaveBottom:
    sta SharedBottom
    lda a:6,x
    sec
    sbc a:22,x
    cmp BoxRight
    bmi HaveRight
    lda BoxRight

    ;; The column right of it.
    HaveRight:
    sta SharedRight
    lda SharedBottom
    cmp SharedTop
    bmi Done
    lda SharedRight
    cmp SharedLeft
    bmi Done
    CallTakeCursorAway
    lda #$4000
    tsb ShieldState

    ;; Returns.
    Done:
    plb
    pld
.endif
    rtl
.endproc

;; Draws the cursor again after a drawing that took it from the screen, or during which it moved, through
;; <UnshieldCursorVector>.
.proc UnshieldCursor
    phd
    tdc
    tax
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    bit ShieldState
    bvs Draw
    lda #$2000
    and ShieldState
    beq Done
    CallTakeCursorAway

    ;; Draws it.
    Draw:
    CallPutCursor

    ;; The shield is off.
    Done:
    stz ShieldState
    pld
    rtl
.endproc

;; Moves the cursor to a point at once. This is function $93, which the reference does not have.
;; Out: A = 0, carry = clear
.proc MoveCursor
    ;; The line.
    MovedLine = $09

    ;; The column.
    MovedColumn = $0B

    StartCursorCall 4
    bit CursorLevel
    bmi SetPlace
    bit CursorObscured
    bmi SetPlace
    phx
    CallTakeCursorAway
    plx

    ;; Sets the place.
    SetPlace:
    lda MovedLine,s
    sta PointerLine
    lda MovedColumn,s
    sta PointerColumn
    bit CursorLevel
    bmi Done
    bit CursorObscured
    bmi Done
    CallPutCursor

    ;; Ends the call.
    Done:
    jmp ReturnBusy4::PullPage
.endproc

;; SetIntUse: whether the cursor moves at a scan line's interrupt, so that it does not flicker, or at once.
;; Out: A = 0, carry = clear
.proc SetIntUse
    ;; 0 to move the cursor at once.
    UseInterrupts = $09

    StartCursorCall 2
    php
    sei
    lda UseInterrupts + 1,s
    beq SetUse
    lda #$8000

    ;; Sets the flag.
    SetUse:
    sta CursorInterrupts
    plp
    jmp ReturnBusy2::PullPage
.endproc

;; Moves the cursor for an interrupt, from the vector <VECTOR_CURSOR>: at once, or by asking for the interrupt of the
;; scan line at the cursor's place.
;; In: 4,s = the line, a word, 6,s = the column, a word
.proc MoveCursorAtInterrupt
    ;; The line.
    MovedLine = $0A

    ;; The column.
    MovedColumn = $0C

    ;; The address of the table of the sets' work areas.
    WorkAreas = $03

    lda SystemWorkAreas + 2
    pha
    lda SystemWorkAreas
    pha
    phd
    tsc
    tcd
    ldy #4 * QUICKDRAW

    ; QuickDraw II has not started.
    lda [WorkAreas],y
    beq Done
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    bit CursorInterrupts
.if ROM_VERSION = 3
    bpl AskForLine
.else
    bpl MoveNow
    lda LineWaiting
    beq AskForLine
.endif
    jsr ClearLineInterrupt

    ;; Keeps the new place, and sets the line's bit. ROM 03 leaves the bit alone when <CursorInterrupts> is off.
    AskForLine:
    lda MovedColumn,s
    sta NewColumn
    lda MovedLine,s
    sta NewLine
.if ROM_VERSION = 3
    bit CursorInterrupts
    bpl MoveNow
.endif
    cmp #SCREEN_LINES
    bcc HaveLine
    lda #0

    ;; A line off the screen counts as 0.
    HaveLine:
    tax
    lda ScreenControlBytes,x
    ora #CONTROL_INTERRUPT
    sta ScreenControlBytes,x
    lda #$8000
    sta LineWaiting
    bra Done

    ;; Moves it now.
    MoveNow:
.if ROM_VERSION = 3
    jsr MoveToNewPlace
.else
    bit ShieldState
    bmi SetPlace
    bit CursorLevel
    bmi SetPlace
    bit CursorObscured
    bmi SetPlace
    CallTakeCursorAway

    ;; Sets the place.
    SetPlace:
    lda MovedLine,s
    sta PointerLine
    lda MovedColumn,s
    sta PointerColumn
    bit CursorLevel
    bmi GoDone
    stz CursorObscured
    bit ShieldState
    bmi MoveLater
    CallPutCursor

    ;; Ends.
    GoDone:
    bra Done

    ;; Something is drawn: <UnshieldCursor> draws the cursor.
    MoveLater:
    lda #$2000
    tsb ShieldState
.endif

    ;; Removes the parameters.
    Done:
    pld
    pla
    pla
    phb
    plx
    ply
    pla
    pla
    phy
    phx
    plb
    rtl
.endproc

;; Moves the cursor to the place that <MoveCursorAtInterrupt> keeps, at the interrupt of the scan line.
;; Out: carry = clear, the interrupt is served
.proc ScanLineInterrupt
    ;; The address of the table of the sets' work areas.
    WorkAreas = $03

    .a8
    .i8
    php
    rep #%00110000
    .a16
    .i16
    lda SystemWorkAreas + 2
    pha
    lda SystemWorkAreas
    pha
    phd
    tsc
    tcd
    ldy #4 * QUICKDRAW
    lda [WorkAreas],y
    clc
    adc #QUICKDRAW_PAGE_1
    tcd
    jsr ClearLineInterrupt
.if ROM_VERSION = 3
    jsr MoveToNewPlace
    pld
    pla
    pla
    plp
    .a8
    .i8
    lda #CLEAR_SCAN_LINE
    sta l:VgcInterruptClear
    clc
    rtl
.else
    bit ShieldState
    bmi SetPlace
    bit CursorLevel
    bmi SetPlace
    bit CursorObscured
    bmi SetPlace
    CallTakeCursorAway

    ;; Sets the place.
    SetPlace:
    lda NewLine
    sta PointerLine
    lda NewColumn
    sta PointerColumn
    bit CursorLevel
    bmi GoDone
    stz CursorObscured
    bit ShieldState
    bmi MoveLater
    CallPutCursor

    ;; Ends.
    GoDone:
    bra Done

    ;; Something is drawn: <UnshieldCursor> draws the cursor.
    MoveLater:
    lda #$2000
    tsb ShieldState

    ;; Ends the interrupt.
    Done:
    pld
    pla
    pla
    plp
    .a8
    .i8
    lda #CLEAR_SCAN_LINE
    sta l:VgcInterruptClear
    clc
    rtl
.endif
.endproc
.a16
.i16

.if ROM_VERSION = 3
;; Moves the cursor to the place in <NewLine>. When something is drawn, <UnshieldCursor> draws it.
.proc MoveToNewPlace
    bit ShieldState
    bmi SetPlace
    bit CursorLevel
    bmi SetPlace
    bit CursorObscured
    bmi SetPlace
    CallTakeCursorAway

    ;; Sets the place.
    SetPlace:
    lda NewLine
    sta PointerLine
    lda NewColumn
    sta PointerColumn
    bit CursorLevel
    bmi GoDone
    lda CursorObscured
    stz CursorObscured
    bit ShieldState
    bmi MoveLater
    CallPutCursor

    ;; Ends.
    GoDone:
    bra Done

    ;; Something is drawn. A cursor that was obscured isn't on the screen.
    MoveLater:
    tax
    beq OnScreen
    lda #$4000
    tsb ShieldState

    ;; <UnshieldCursor> takes the cursor away first.
    OnScreen:
    lda #$2000
    tsb ShieldState

    ;; Returns.
    Done:
    rts
.endproc
.endif

;; Ends the request for the interrupt of the line in <NewLine>.
.proc ClearLineInterrupt
    lda NewLine
    cmp #SCREEN_LINES
    bcc HaveLine
    lda #0

    ;; A line off the screen counts as 0.
    HaveLine:
    tax
    lda ScreenControlBytes,x
    and #$FFFF - CONTROL_INTERRUPT
    sta ScreenControlBytes,x
    stz LineWaiting
    rts
.endproc

;; Draws the cursor, and saves the pixels under it, through `PutCursorVector`, but not in ROM 00.
.proc PutCursor
    phb
.if ROM_VERSION = 3
    lda ShadowRegister
    and #SHADOW_NO_SUPER_HI_RES
    bne NoShadow
    pea (SHADOWED_BANK << 8) | SHADOWED_BANK
    bra HaveBank

    ;; It is in the screen's own memory.
    NoShadow:
.endif
    pea (SCREEN_BANK << 8) | SCREEN_BANK
.if ROM_VERSION = 3

    ;; Has the bank.
    HaveBank:
.endif
    plb
    plb
    lda PointerLine
    sec
    sbc HotLine
    sta CursorTop
    sta BoxTop
    sta ScreenRow
    clc
    adc CursorHeight
    sta CursorBottom
    sta BoxBottom
    lda PointerColumn
    sec
    sbc HotColumn
    sta CursorLeft
    sta BoxLeft
    lda CursorWords
    asl a
    asl a
    bit CursorScb - 1
.if ROM_VERSION = 0

    ; A bug of Apple's: this is the wrong way about, so the width is half of the cursor's with 640 pixels a line, and
    ; twice as much with 320.
    bmi HaveWidth
.else
    bpl HaveWidth
.endif
    asl a

    ;; The pixels of a line of the cursor.
    HaveWidth:
    clc
    adc CursorLeft
    sta CursorRight
    sta BoxRight
    clc
    lda #$FFFC
    bit CursorScb - 1
    bpl HaveBoundary
    asl a

    ;; The left edge of the box goes back to a word's boundary.
    HaveBoundary:
    tay
    and BoxLeft
    sta BoxLeft
    tya
    and BoxRight
    bcs RoundUp
    adc #4
    bra SetRight

    ;; The right edge goes on to one.
    RoundUp:
.if ROM_VERSION = 0
    clc
    adc #8
.else
    adc #7
.endif

    ;; The box's right edge.
    SetRight:
    sta BoxRight
    bit CursorScb - 1
    bmi Wide
    lda CursorLeft
    asl a
    lda CursorLeft
    ror a
    and #$FFFE
    sta CursorFirst
    lda CursorLeft
    and #3
    bra HavePixel

    ;; A pixel has two bits.
    Wide:
    lda CursorLeft
    asl a
    php
    lda CursorLeft
    ror a
    plp
    ror a
    and #$FFFE
    sta CursorFirst
    lda CursorLeft
    and #7

    ;; A is the place of the left pixel in its word.
    HavePixel:
    asl a
    asl a
    asl a
    tax
    lda CursorImages,x
    sta ImageLine
    lda CursorImages + 1,x
    sta ImageLine + 1
    lda CursorImages + 4,x
    sta MaskLine
    lda CursorImages + 5,x
    sta MaskLine + 1
    lda CursorData
    sta SavedLine
    lda CursorData + 1
    sta SavedLine + 1
    lda CursorTop
    sta ScreenRow

    ;; Draws a line.
    NextRow:
    lda ScreenRow
    bpl OnScreen
    jmp RowDone

    ;; The line is not above the screen.
    OnScreen:
    cmp #SCREEN_LINES
    bmi AboveEnd
    jmp Done

    ;; The line is on the screen.
    AboveEnd:
    cmp CursorBottom
    bmi DrawRow
    jmp Done

    ;; Its first word.
    DrawRow:
    lda CursorWords
    dec a
    sta CursorWordsLeft
    lda CursorFirst
    sta ScreenIndex
    lda ScreenRow
    asl a
    tax
    lda SuperHiResLines,x
    sta ScreenLine
    stz CursorIndex

    ;; Saves a word of the screen, and draws the cursor's on it.
    NextWord:
    ldy ScreenIndex
    bmi OffScreen
    cpy #SCREEN_ROW_BYTES
    bpl OffScreen
    lda (ScreenLine),y
    ldy CursorIndex
    sta [SavedLine],y

    ; The cursor's mask is OR, and its image exclusive OR.
    lda [MaskLine],y
    tyx
    ldy ScreenIndex
    ora (ScreenLine),y
    txy
    eor [ImageLine],y
    ldy ScreenIndex
    sta (ScreenLine),y
    inx
    inx
    stx CursorIndex
    iny
    iny
    sty ScreenIndex

    ;; Goes on to the next word.
    WordDone:
    dec CursorWordsLeft
    bpl NextWord
    bra RowDone

    ;; The word is left or right of the screen.
    OffScreen:
    inc ScreenIndex
    inc ScreenIndex
    inc CursorIndex
    inc CursorIndex
    bra WordDone

    ;; The next line of the image, the mask and the saved pixels.
    RowDone:
    inc ScreenRow
    lda CursorWords
    asl a
    tax
    clc
    adc ImageLine
    sta ImageLine
    txa
    clc
    adc MaskLine
    sta MaskLine
    txa
    inc a
    inc a
    clc
    adc SavedLine
    sta SavedLine
    jmp NextRow

    ;; Returns.
    Done:
    plb
    rtl
.endproc

;; Puts the pixels under the cursor back, through `TakeCursorAwayVector`, but not in ROM 00.
.proc TakeCursorAway
    phb
.if ROM_VERSION = 3
    lda ShadowRegister
    and #SHADOW_NO_SUPER_HI_RES
    bne NoShadow
    pea (SHADOWED_BANK << 8) | SHADOWED_BANK
    bra HaveBank

    ;; It is in the screen's own memory.
    NoShadow:
.endif
    pea (SCREEN_BANK << 8) | SCREEN_BANK
.if ROM_VERSION = 3

    ;; Has the bank.
    HaveBank:
.endif
    plb
    plb
    lda CursorTop
    sta ScreenRow
    lda CursorData
    sta SavedLine
    lda CursorData + 1
    sta SavedLine + 1
    stz CursorIndex

    ;; Writes a line.
    NextRow:
    lda ScreenRow
    bpl OnScreen
    jmp RowDone

    ;; The line is not above the screen.
    OnScreen:
    cmp #SCREEN_LINES
    bmi AboveEnd
    jmp Done

    ;; The line is on the screen.
    AboveEnd:
    cmp CursorBottom
    bmi WriteRow
    jmp Done

    ;; Its first word.
    WriteRow:
    lda CursorWords
    dec a
    sta CursorWordsLeft
    lda CursorFirst
    sta ScreenIndex
    lda ScreenRow
    asl a
    tax
    lda SuperHiResLines,x
    sta ScreenLine
    stz CursorIndex

    ;; Writes a word.
    NextWord:
    ldy ScreenIndex
    bmi OffScreen
    cpy #SCREEN_ROW_BYTES
    bpl OffScreen
    tyx
    ldy CursorIndex
    lda [SavedLine],y
    iny
    iny
    sty CursorIndex
    txy
    sta (ScreenLine),y
    iny
    iny
    sty ScreenIndex

    ;; Goes on to the next word.
    WordDone:
    dec CursorWordsLeft
    bpl NextWord
    bra RowDone

    ;; The word is left or right of the screen.
    OffScreen:
    inc ScreenIndex
    inc ScreenIndex
    inc CursorIndex
    inc CursorIndex
    bra WordDone

    ;; The next line of the saved pixels.
    RowDone:
    inc ScreenRow
    lda CursorWords
    inc a
    asl a
    clc
    adc SavedLine
    sta SavedLine
    jmp NextRow

    ;; Returns.
    Done:
    plb
    rtl
.endproc
