; retrocore: style=strict
;; The call that makes a window.

;; NewWindow: makes a window, and puts it in its place in the list. The caller's result is the pointer to it, or 0.
;;
;; The definition procedure gives the size of the window's record and its place. Parameters of the size 0
;; have the pointer to the program's own.
;; Out: A = the error or 0, carry = set for an error
.proc NewWindow
    ;; The pointer to the parameters.
    ParametersPointer = $09

    ;; The pointer to the window.
    Result = $0D

    ;; The pointer to the parameters.
    Parameters = $C4

    ;; The size of the record.
    RecordSize = $DE

    ;; The definition procedure.
    Procedure = $AE

    ;; The pointer to the window's rectangle.
    PlacePointer = $AE

    jsl IncrementBusyVector
    phd
    tcd
    lda ParametersPointer,s
    sta Parameters
    lda ParametersPointer + 2,s
    sta Parameters + 2
    lda #0
    sta Result,s
    sta Result + 2,s
    lda [Parameters]
    beq OwnProcedure
    ldy #PARAMETERS_FRAME
    lda [Parameters],y
    and #FRAME_ALERT
    bne ForAlert
    lda #WindowDefinition & $FFFF
    ldy #(FIRMWARE_BANK + WindowDefinition) >> 8
    bra HasProcedure

    ;; The parameters have the frame of an alert.
    ForAlert:
    lda #AlertDefinition & $FFFF
    ldy #(FIRMWARE_BANK + AlertDefinition) >> 8
    bra HasProcedure

    ;; After a size of 0, there is only the pointer to the definition procedure, and what that needs.
    OwnProcedure:
    ldy #3
    lda [Parameters],y
    pha
    dey
    lda [Parameters],y
    ply

    ;; A and Y have the address, with a byte in common.
    HasProcedure:
    sta Procedure
    sty Procedure + 1
    ldx #7
    stz WindowPointer
    stz WindowPointer + 2
    jsr CallDefinition
    sta WindowPointer
    stx WindowPointer + 2
    bcs Failed
    txy
    bmi HasRecord
    clc
    adc #WINDOW_RECORD_MORE
    sta RecordSize
    jsr NewWindowBlock
    sta WindowPointer
    stx WindowPointer + 2
    bcc Allocated
    ldy #ERROR_NO_MEMORY

    ;; Ends with the error in Y.
    Failed:
    phb
    brl EndWithLongAndError & $FFFF

    ;; There is room for the record: clears it.
    Allocated:
    ldy #2
    lda [WindowPointer],y
    tay
    lda [WindowPointer]
    sta WindowPointer
    sty WindowPointer + 2
    lda RecordSize
    and #$FFFE
    tay
    lda #0
    bra CheckEnd

    ;; The next word, from the end.
    ClearWord:
    sta [WindowPointer],y

    ;; Is it the last?
    CheckEnd:
    dey
    dey
    bpl ClearWord
    ldy #WINDOW_FRAME
    lda #FRAME_ALLOCATED
    sta [WindowPointer],y

    ;; The definition procedure can also give the pointer to a record, with bit 31.
    HasRecord:
    lda WindowPointer + 2
    and #$7FFF
    sta WindowPointer + 2
    jsr KeepPort
    jsr LoadWindowPointer
    phx
    pha
    ldx #TOOL_OPEN_PORT
    jsl ToolDispatcher
    bcc PortIsOpen
    tay

    ;; Puts the port back, and ends with the error.
    FailedLater:
    phy
    jsr RestorePort
    ply
    phb
    brl EndWithLongAndError & $FFFF

    ;; The port is open.
    PortIsOpen:
    ldy #WINDOW_DEFINITION
    lda Procedure
    sta [WindowPointer],y
    iny
    lda Procedure + 1
    sta [WindowPointer],y
    ldx #WINDOW_MESSAGE_POSITION
    jsr SendWindowMessage
    bcs FailedLater
    sta PlacePointer
    stx PlacePointer + 2
    ldy #6

    ;; Copies the window's rectangle.
    CopyWord:
    lda [PlacePointer],y
    tyx
    sta BoxTop,x
    dey
    dey
    bpl CopyWord
    lda BoxRight
    sec
    sbc BoxLeft
    pha
    lda BoxBottom
    sec
    sbc BoxTop
    pha
    ldx #TOOL_SET_PORT_SIZE
    jsl ToolDispatcher
    pei (BoxLeft)
    pei (BoxTop)
    ldx #TOOL_MOVE_PORT_TO
    jsl ToolDispatcher
    jsr ResetOrigin
    ldy #WINDOW_STRUCTURE

    ;; Makes the three regions.
    NewRegion:
    phy
    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    pla
    plx
    ply
    sta [WindowPointer],y
    iny
    iny
    txa
    sta [WindowPointer],y
    iny
    iny
    cpy #WINDOW_CONTROLS
    bne NewRegion
    jsr LoadFrame
    ldx #WINDOW_MESSAGE_NEW
    jsr SendWindowMessage
    jsr TakeFrameControls
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    and #$FFFF - FRAME_HIGHLIGHTED
    sta [WindowPointer],y
    ldx #WINDOW_MESSAGE_BEHIND
    jsr SendWindowMessage
    sta Subject
    stx Subject + 2
    jsr IsWindowVisible
    bne IsVisible
    ldy #WINDOW_VISIBLE + 2
    jsr PushWindowLong
    ldx #TOOL_SET_EMPTY_RGN
    jsl ToolDispatcher
    bra PutInList

    ;; It is visible. Is it to be the first one?
    IsVisible:
    lda #$FFFF
    cmp Subject
    bne PutInList
    cmp Subject + 2
    bne PutInList
    jsr LoadFirstVisible
    beq PutInList
    pei (Subject + 2)
    pei (Subject)
    pei (WindowPointer + 2)
    pei (WindowPointer)
    sta WindowPointer
    stx WindowPointer + 2

    ; With a flag, the window before keeps its highlighted frame.
    ldy #GLOBALS_FLAGS
    lda [GlobalPointer],y
    bne LoadNew
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushDesktopRegion
    jsr PushClip
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    jsr ClearHighlighted
    jsr Deactivate
    jsr DrawChanged

    ;; Takes the new window again.
    LoadNew:
    pla
    sta WindowPointer
    pla
    sta WindowPointer + 2
    pla
    sta Subject
    pla
    sta Subject + 2

    ;; 0 has the window be the last one.
    PutInList:
    jsr ClipToDesktop
    lda Subject
    ora Subject + 2
    bne Insert
    dec Subject + 2
    dec Subject
    dec Subject

    ;; Puts it in the list.
    Insert:
    jsr LoadBehind
    jsr InsertInList
    jsr LoadFirstVisible
    cmp WindowPointer
    bne DrawIt
    cpx WindowPointer + 2
    bne DrawIt
    jsr SetHighlighted
    jsr Activate

    ;; Draws its frame.
    DrawIt:
    jsr FindVisibleRegions
    jsr NewWorkRegion
    ldy #WINDOW_STRUCTURE + 2
    jsr PushWindowLong
    jsr PushWorkRegion
    ldx #TOOL_COPY_RGN
    jsl ToolDispatcher
    jsr DrawFrameIn
    jsr DisposeWorkRegion
    jsr LoadWindowPointer
    sta Result,s
    txa
    sta Result + 2,s
    jsr RestorePort
    jsr RestorePort
    phb
    brl EndWithLong & $FFFF
.endproc

;; Takes the frame's controls, which <LoadFrame> has put in the record of the Window Manager's port, back to the
;; window, and ends what it began.
.proc TakeFrameControls
    ldy #GLOBALS_CONTROLS
    lda [GlobalPointer],y
    tax
    iny
    iny
    lda [GlobalPointer],y
    ldy #WINDOW_FRAME_CONTROLS + 2
    sta [WindowPointer],y
    dey
    dey
    txa
    sta [WindowPointer],y
    brl EndFrame
.endproc
