; retrocore: style=strict
;; The drawing of the desktop, the clipping region, and the calls for the desktop.

;; Draws the desktop in the Window Manager's port, as the highest byte of <DesktopPattern> has it.
;;
;; 0 is for a program's routine, whose address the other bytes have. <DESKTOP_KIND_PATTERN> is for the pointer to a
;; pattern, and the kind of <DESKTOP_COLOR> for a color. 1 is for the pointer to the record of a handle, whose block
;; has a pattern or a picture.
.proc DrawDesktop
    lda DesktopPattern + 2
    and #$FF00
    xba
    cmp #$0080
    beq FillWithPattern
    cmp #DESKTOP_COLOR >> 8
    beq FillWithColor
    asl a
    tax
    jmp (DesktopKinds,x)
.endproc

;; Where <DrawDesktop> goes for the kinds 0 and 1.
DesktopKinds:
    .word CallDesktopRoutine
    .word DrawFromHandle

;; Fills the desktop with a pattern.
.proc FillWithPattern
    jsr PushScreenBox
    pei (DesktopPattern + 2)
    pei (DesktopPattern)
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Fills it with a color.
.proc FillWithColor
    jsr PushScreenBox
    ldy DesktopPattern
    lda GlobalPointer
    ldx GlobalPointer + 2
    jsr LoadPattern::MakeWindowPattern
    phx
    phy
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Has the program's routine draw it.
.proc CallDesktopRoutine
    ldx DesktopPattern + 1
    lda DesktopPattern
    jsl FIRMWARE_BANK + CallRoutine
    rts
.endproc

;; Draws a pattern or a picture from a block, which is locked for that. The block has eight bytes before it, with the
;; kind in the last two.
.proc DrawFromHandle
    ;; The pointer to the block.
    BlockPointer = $DE

    ;; The pointer to the handle's record.
    BlockHandle = $92

    ldy #HANDLE_ATTRIBUTES
    lda [BlockHandle],y
    pha
    ora #ATTRIBUTE_LOCKED
    sta [BlockHandle],y
    pei (BlockPointer + 2)
    pei (BlockPointer)
    ldy #2
    lda [BlockHandle],y
    sta BlockPointer + 2
    lda [BlockHandle]
    sta BlockPointer
    ldy #6
    lda [BlockPointer],y
    asl a
    tax
    jsr (DesktopBlocks,x)
    pla
    sta BlockPointer
    pla
    sta BlockPointer + 2
    ldy #HANDLE_ATTRIBUTES
    pla
    sta [BlockHandle],y
    rts
.endproc

;; The routines for the two kinds of blocks.
DesktopBlocks:
    .word FillFromBlock
    .word DrawDesktopPicture

;; Fills the desktop with the pattern in the block.
.proc FillFromBlock
    jsr PushScreenBox
    jsr LoadBlockData
    phx
    pha
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Draws the picture in the block, which has the pixels of a whole screen.
.proc DrawDesktopPicture
    jsr LoadBlockData
    ldy #GLOBALS_PICTURE_PIXELS
    sta [GlobalPointer],y
    iny
    iny
    txa
    sta [GlobalPointer],y
    jsr PushPicture
    lda #GLOBALS_PICTURE_BOX
    jsr PushPicture::PushPlace
    lda #0
    pha
    pha
    pha
    ldx #TOOL_PP_TO_PORT
    jsl ToolDispatcher
    rts
.endproc

;; Out: A = the low word of the pointer to what comes after the block's first eight bytes, X = its high word
.proc LoadBlockData
    ldx Work + 2
    lda Work
    clc
    adc #8
    bcc Exit
    inx

    ;; The pointer is right.
    Exit:
    rts
.endproc

;; Finds the visible region of each window's port, and the program's region of the desktop.
;;
;; The search ends at the window in the long word on the stack, which is always 0 here: at the end of the list.
.proc FindVisibleRegions
    ;; The low word of the pointer to the window to end at.
    EndLow = $01

    ;; Its high word.
    EndHigh = $03

    lda #0
    tax
    pei (WindowPointer)
    pei (WindowPointer + 2)
    phx
    pha
    lda BackgroundRegion + 1
    beq Start
    jsr PushDesktopRegion
    pei (BackgroundRegion + 2)
    pei (BackgroundRegion)
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher

    ;; Starts with the first window.
    Start:
    lda FirstWindow
    ldy FirstWindow + 2
    bra CheckEnd

    ;; The content without the windows before this one is what is visible of it, in its own coordinates.
    NextWindow:
    jsr IsWindowVisible
    beq GoOn
    ldy #WINDOW_CONTENT + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr RemoveFrontWindows
    jsr PushClip
    ldy #WINDOW_BOUNDS_LEFT
    jsr PushWindowLong
    ldx #TOOL_OFFSET_RGN
    jsl ToolDispatcher
    jsr PushClip
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    lda BackgroundRegion + 1
    beq GoOn
    pei (BackgroundRegion + 2)
    pei (BackgroundRegion)
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    pei (BackgroundRegion + 2)
    pei (BackgroundRegion)
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher

    ;; Goes on with the next window.
    GoOn:
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tay
    lda [WindowPointer]

    ;; Is it the end?
    CheckEnd:
    sta WindowPointer
    sty WindowPointer + 2
    cmp EndLow,s
    bne NextWindow
    tya
    cmp EndHigh,s
    bne NextWindow
    jsr ClipToDesktop
    pla
    pla
    pla
    sta WindowPointer + 2
    pla
    sta WindowPointer
    rts
.endproc

;; Has the clipping region be the desktop without the windows before this one. Nothing calls this.
.proc ClipToFront
    jsr ClipToDesktop
    brl RemoveWindows
.endproc

;; Takes the windows before this one from the clipping region.
;; Out: A = 0 if something is left, zero = set if something is left
.proc RemoveFrontWindows
    jsr PushDesktopRegion
    jsr PushClip
    jsr PushClip
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    brl RemoveWindows
.endproc

;; Has the clipping region be the desktop.
.proc ClipToDesktop
    jsr PushDesktopRegion
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    rts
.endproc

;; Takes all visible windows before the one in <WindowPointer> from the clipping region.
;; Out: A = 0 if something is left, zero = set if something is left
.proc RemoveWindows
    ;; The pointer to the record of a window before it.
    Other = $DE

    lda FirstWindow
    ldx FirstWindow + 2
    bra CheckWindow

    ;; Is it visible?
    NextWindow:
    ldy #WINDOW_FRAME
    lda [Other],y
    and #$0020
    beq GoOn
    jsr PushClip
    ldy #WINDOW_STRUCTURE + 2
    lda [Other],y
    pha
    dey
    dey
    lda [Other],y
    pha
    jsr PushClip
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher

    ;; Goes on with the next one.
    GoOn:
    ldy #WINDOW_NEXT + 2
    lda [Other],y
    tax
    lda [Other]

    ;; Is this the window itself?
    CheckWindow:
    sta Other
    stx Other + 2
    cmp WindowPointer
    bne NextWindow
    cpx WindowPointer + 2
    bne NextWindow
    brl IsClipEmpty
.endproc

;; Tests <WorkRegion> as <IsClipEmpty> does the clipping region. Nothing calls this.
.proc IsWorkEmpty
    pha
    jsr PushWorkRegion
    bra IsClipEmpty::Test
.endproc

;; Is the clipping region empty?
;; Out: A = not 0 if it is, zero = clear if it is
.proc IsClipEmpty
    pha
    jsr PushClip

    ;; The handle of the region is on the stack.
    Test:
    ldx #TOOL_EMPTY_RGN
    jsl ToolDispatcher
    pla
    rts
.endproc

;; The call Desktop: does one of nine things with the desktop's region or pattern. The Window Manager itself uses 2 to
;; find the region for a window's size.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, or 2 with carry set for a tool set that hasn't started
.proc DesktopCommand
    ;; The parameter: its low word.
    ParameterLow = $09

    ;; Its high word.
    ParameterHigh = $0B

    ;; What to do, as <DesktopCommands> has it.
    Command = $0D

    ;; The caller's result.
    Result = $0F

    tax
    bne IsActive
    lda #2
    sec
    rtl

    ;; The tool set is active.
    IsActive:
    jsl IncrementBusyVector
    phd
    tcd
    lda Command,s
    asl a
    tax
    lda FIRMWARE_BANK + DesktopCommands,x
    pha
    lda ParameterHigh + 2,s
    tax
    lda ParameterLow + 2,s
    rts
.endproc

;; Where <DesktopCommand> goes on: subtract a region, add one, give the desktop's region, set it, give the pattern,
;; set it, give the region without the windows, set the program's region, and find the pattern to start with.
DesktopCommands:
    .word ChangeDesktop - 1
    .word ChangeDesktop - 1
    .word GetDesktopRegion - 1
    .word SetDesktopRegion - 1
    .word GetDesktopPattern - 1
    .word SetDesktopPattern - 1
    .word GetVisibleDesktop - 1
    .word SetBackgroundRegion - 1
    .word LoadDesktop - 1

;; Command 8: takes the desktop's pattern or picture from the Message Center, if there is one.
.proc LoadDesktop
    ;; The handle of the message.
    MessageHandle = $DE

    lda #24
    ldx #0
    ldy ToolUser
    jsr NewBlock & $FFFF
    sta MessageHandle
    stx MessageHandle + 2
    pea MESSAGE_GET
    pea MESSAGE_DESKTOP
    phx
    pha
    ldx #TOOL_MESSAGE_CENTER
    jsl ToolDispatcher
    bcc HasMessage
    pei (MessageHandle + 2)
    pei (MessageHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    brl GetDesktopPattern::End

    ;; There is one: the kind of the desktop is 1.
    HasMessage:
    lda MessageHandle
    sta DesktopPattern
    lda MessageHandle + 2
    ora #$0100
    sta DesktopPattern + 2
    brl GetDesktopPattern::End
.endproc

;; Command 7: stores the handle of the program's region.
.proc SetBackgroundRegion
    sta BackgroundRegion
    stx BackgroundRegion + 2
    bra GetDesktopPattern::End
.endproc

;; Commands 0 and 1: takes a region from the desktop, or adds it.
.proc ChangeDesktop
    ;; The command, with 12 more bytes on the stack.
    CommandLater = $19

    pei (DesktopRegion + 2)
    pei (DesktopRegion)
    phx
    pha
    pei (DesktopRegion + 2)
    pei (DesktopRegion)
    ldx #TOOL_UNION_RGN
    lda CommandLater,s
    bne Change
    ldx #TOOL_DIFF_RGN

    ;; X has the number of the call.
    Change:
    jsl ToolDispatcher
    jsr FindVisibleRegions
    bra GetDesktopPattern::End
.endproc

;; Command 3: stores the handle of the desktop's region.
.proc SetDesktopRegion
    sta DesktopRegion
    stx DesktopRegion + 2
    jsr FindVisibleRegions
.endproc

;; Command 2: gives the handle of the desktop's region.
.proc GetDesktopRegion
    lda DesktopRegion
    ldx DesktopRegion + 2
    bra GetDesktopPattern::StoreResult
.endproc

;; Command 5: stores the desktop's pattern, and draws the desktop with it.
.proc SetDesktopPattern
    sta DesktopPattern
    stx DesktopPattern + 2
    bra GetVisibleDesktop::Find
.endproc

;; Command 6: has a region be the desktop without the visible windows.
.proc GetVisibleDesktop
    sta WorkRegion
    stx WorkRegion + 2

    ;; Command 5 comes here too.
    Find:
    jsr UseWindowPort
    jsr ClipToDesktop
    stz WindowPointer
    stz WindowPointer + 2
    jsr RemoveWindows
    lda 13,s
    cmp #6
    bne Draw
    jsr PushClip
    jsr PushWorkRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    bra Finish

    ;; Draws the desktop.
    Draw:
    jsr DrawDesktop

    ;; Ends the command.
    Finish:
    jsr ClipToDesktop
    jsr RestorePort
    bra GetDesktopPattern::End
.endproc

;; Command 4: gives the desktop's pattern.
.proc GetDesktopPattern
    lda DesktopPattern
    ldx DesktopPattern + 2

    ;; Stores the result.
    StoreResult:
    sta 15,s
    txa
    sta 17,s

    ;; Ends the call.
    End:
    phb
    brl EndWithThreeWords & $FFFF
.endproc
