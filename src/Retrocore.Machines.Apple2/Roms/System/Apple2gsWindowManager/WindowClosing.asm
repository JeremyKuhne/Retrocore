; retrocore: style=strict
;; The call that closes a window.

;; CloseWindow: closes a window and frees its record, its regions and its controls.
;; Out: A = 0, carry = clear
.proc CloseWindow
    jsr BeginWindowCall
    stz MessageArgument
    stz MessageArgument + 2
    ldx #WINDOW_MESSAGE_DISPOSE
    jsr SendWindowMessage
    tax
    beq IsAllowed
    phb
    brl EndWithLong & $FFFF

    ;; The definition procedure can prevent it with a result that isn't 0.
    IsAllowed:
    jsr UseWindowPort
    jsr RemoveWindow
    jsr BeginWindowCall::LoadParameter
    jsr LoadWindowPointer
    phx
    pha
    ldx #TOOL_KILL_CONTROLS
    jsl ToolDispatcher
    bcc KillFrameControls
    pla
    pla
    bra ForgetEvents

    ;; The controls of the frame go too, as if they were the window's.
    KillFrameControls:
    ldy #WINDOW_FRAME_CONTROLS + 2
    lda [WindowPointer],y
    tax
    dey
    dey
    lda [WindowPointer],y
    ldy #WINDOW_CONTROLS
    sta [WindowPointer],y
    iny
    iny
    txa
    sta [WindowPointer],y
    jsr LoadWindowPointer
    phx
    pha
    ldx #TOOL_KILL_CONTROLS
    jsl ToolDispatcher

    ;; An event for the window being active, or not any more, isn't to come.
    ForgetEvents:
    jsr LoadWindowPointer
    cmp ActivatedWindow
    bne CheckDeactivated
    cpx ActivatedWindow + 2
    bne CheckDeactivated
    stz ActivateCount

    ;; Is it the one that was active before?
    CheckDeactivated:
    cmp DeactivatedWindow
    bne CloseItsPort
    cpx DeactivatedWindow + 2
    bne CloseItsPort
    stz DeactivateCount

    ;; Closes the port.
    CloseItsPort:
    phx
    pha
    ldx #TOOL_CLOSE_PORT
    jsl ToolDispatcher
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    and #FRAME_ALLOCATED
    beq End
    pha
    pha
    pei (WindowPointer + 2)
    pei (WindowPointer)
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Ends the call.
    End:
    jsr RestorePort
    phb
    brl EndWithLong & $FFFF
.endproc

;; Takes a window out of the list, has the first one that is visible be the active one, and draws what the window
;; leaves.
.proc RemoveWindow
    ;; The pointer to the record of a window before it.
    Other = $DE

    jsr IsWindowVisible
    bne IsVisible
    jsr FreeRegions
    brl RemoveFromList

    ;; It is visible: what the windows before it leave of it is to be drawn.
    IsVisible:
    jsr NewWorkRegion
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushDesktopRegion
    pei (WorkRegion + 2)
    pei (WorkRegion)
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    lda FirstWindow
    ldx FirstWindow + 2
    bra CheckWindow

    ;; Is the window before it visible?
    NextBefore:
    ldy #WINDOW_FRAME
    lda [Other],y
    and #FRAME_VISIBLE
    beq GoOn
    pei (WorkRegion + 2)
    pei (WorkRegion)
    ldy #WINDOW_STRUCTURE + 2
    lda [Other],y
    pha
    dey
    dey
    lda [Other],y
    pha
    pei (WorkRegion + 2)
    pei (WorkRegion)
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
    bne NextBefore
    cpx WindowPointer + 2
    bne NextBefore
    jsr ClipToDesktop
    jsr FreeRegions
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    pha
    lda [WindowPointer]
    pha
    jsr RemoveFromList
    jsr LoadFirstVisible
    beq DrawBehindIt
    sta WindowPointer
    stx WindowPointer + 2
    ldy #GLOBALS_FLAGS
    lda [GlobalPointer],y
    bne DrawNewFrame
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    and #FRAME_HIGHLIGHTED
    bne DrawNewFrame
    lda [WindowPointer],y
    ora #FRAME_HIGHLIGHTED
    sta [WindowPointer],y
    jsr Activate

    ;; Draws the frame of the new active window.
    DrawNewFrame:
    jsr DrawFrame

    ;; Goes on with the window after it.
    DrawBehindIt:
    pla
    sta WindowPointer
    pla
    sta WindowPointer + 2

    ;; Is there another window?
    NextBehind:
    lda WindowPointer
    ora WindowPointer + 2
    bne IsWindow
    brl DrawRest

    ;; Is it visible?
    IsWindow:
    jsr IsWindowVisible
    bne CheckOverlap
    brl GoOnBehind

    ;; Has it a part in the region?
    CheckOverlap:
    pei (WorkRegion + 2)
    pei (WorkRegion)
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushClip
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr IsClipEmpty
    beq Overlaps
    brl GoOnBehind

    ;; It has. The frame of the new active window is drawn already.
    Overlaps:
    lda WindowPointer
    cmp SearchPointer
    bne DrawItsFrame
    lda WindowPointer + 2
    cmp SearchPointer + 2
    beq FillContent

    ;; Draws its frame.
    DrawItsFrame:
    jsr DrawFrame

    ;; Fills the part of its content, and has it be drawn later.
    FillContent:
    ldy #WINDOW_CONTENT + 2
    jsr PushWindowLong
    jsr PushClip
    jsr PushClip
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr PushClip
    lda WindowPointer
    ldx WindowPointer + 2
    clc
    adc #WINDOW_BACKGROUND
    bcc HasPattern
    inx

    ;; The pointer to its background pattern is right.
    HasPattern:
    phx
    pha
    ldx #TOOL_FILL_RGN
    jsl ToolDispatcher
    jsr PushClip
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldy #WINDOW_UPDATE + 2
    jsr PushWindowLong
    ldx #TOOL_UNION_RGN
    jsl ToolDispatcher
    ldy #GLOBALS_CLIP + 2
    lda [GlobalPointer],y
    tax
    dey
    dey
    lda [GlobalPointer],y
    jsr RegionToPort
    jsr PushClip
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldx #TOOL_UNION_RGN
    jsl ToolDispatcher
    pei (WorkRegion + 2)
    pei (WorkRegion)
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    pei (WorkRegion + 2)
    pei (WorkRegion)
    ldx #TOOL_DIFF_RGN
    jsl ToolDispatcher

    ;; Goes on with the next window.
    GoOnBehind:
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tax
    lda [WindowPointer]
    sta WindowPointer
    stx WindowPointer + 2
    brl NextBehind

    ;; The rest is the desktop's.
    DrawRest:
    lda BackgroundRegion + 1
    beq DrawDesktopPart
    pei (BackgroundRegion + 2)
    pei (BackgroundRegion)
    jsr PushWorkRegion
    pei (BackgroundRegion + 2)
    pei (BackgroundRegion)
    ldx #TOOL_UNION_RGN
    jsl ToolDispatcher

    ;; Draws it.
    DrawDesktopPart:
    pei (WorkRegion + 2)
    pei (WorkRegion)
    jsr PushClip
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr DisposeWorkRegion
    jsr DrawDesktop
    jsr ClipToDesktop
    rts
.endproc

;; Frees the window's regions, after its visible region has been made empty.
.proc FreeRegions
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldx #TOOL_SET_EMPTY_RGN
    jsl ToolDispatcher
    ldy #WINDOW_UPDATE + 2
    jsr FreeRegion
    ldy #WINDOW_CONTENT + 2
    jsr FreeRegion
    ldy #WINDOW_STRUCTURE + 2

    ;; Frees the region whose handle's high word is at the place Y.
    FreeRegion:
    jsr PushWindowLong
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    rts
.endproc
