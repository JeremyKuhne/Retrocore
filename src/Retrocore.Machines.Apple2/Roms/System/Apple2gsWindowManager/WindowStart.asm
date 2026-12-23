; retrocore: style=strict
;; The Window Manager's table of functions, and the calls that start and end it.

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
WindowFunctions:
    .dword (WindStartUp - WindowFunctions) / 4
    .dword FIRMWARE_BANK + WindBootInit - 1
    .dword FIRMWARE_BANK + WindStartUp - 1
    .dword FIRMWARE_BANK + WindShutDown - 1
    .dword FIRMWARE_BANK + WindVersion - 1
    .dword FIRMWARE_BANK + WindReset - 1
    .dword FIRMWARE_BANK + WindStatus - 1
    .dword FIRMWARE_BANK + WindBootInit - 1
    .dword FIRMWARE_BANK + WindBootInit - 1
    .dword FIRMWARE_BANK + NewWindow - 1
    .dword FIRMWARE_BANK + CheckUpdate - 1
    .dword FIRMWARE_BANK + CloseWindow - 1
    .dword FIRMWARE_BANK + DesktopCommand - 1
    .dword FIRMWARE_BANK + SetWTitle - 1
    .dword FIRMWARE_BANK + GetWTitle - 1
    .dword FIRMWARE_BANK + SetFrameColor - 1
    .dword FIRMWARE_BANK + GetFrameColor - 1
    .dword FIRMWARE_BANK + SelectWindow - 1
    .dword FIRMWARE_BANK + HideWindow - 1
    .dword FIRMWARE_BANK + ShowWindow - 1
    .dword FIRMWARE_BANK + SendBehind - 1
    .dword FIRMWARE_BANK + FrontWindow - 1
    .dword FIRMWARE_BANK + SetInfoDraw - 1
    .dword FIRMWARE_BANK + FindWindow - 1
    .dword FIRMWARE_BANK + TrackGoAway - 1
    .dword FIRMWARE_BANK + MoveWindow - 1
    .dword FIRMWARE_BANK + DragWindow - 1
    .dword FIRMWARE_BANK + GrowWindow - 1
    .dword FIRMWARE_BANK + SizeWindow - 1
    .dword FIRMWARE_BANK + TaskMaster - 1
    .dword FIRMWARE_BANK + BeginUpdate - 1
    .dword FIRMWARE_BANK + EndUpdate - 1
    .dword FIRMWARE_BANK + GetWMgrPort - 1
    .dword FIRMWARE_BANK + PinRect - 1
    .dword FIRMWARE_BANK + HiliteWindow - 1
    .dword FIRMWARE_BANK + ShowHide - 1
    .dword FIRMWARE_BANK + BringToFront - 1
    .dword FIRMWARE_BANK + WindNewRes - 1
    .dword FIRMWARE_BANK + TrackZoom - 1
    .dword FIRMWARE_BANK + ZoomWindow - 1
    .dword FIRMWARE_BANK + SetWRefCon - 1
    .dword FIRMWARE_BANK + GetWRefCon - 1
    .dword FIRMWARE_BANK + GetNextWindow - 1
    .dword FIRMWARE_BANK + GetSysWFlag - 1
    .dword FIRMWARE_BANK + GetWFrame - 1
    .dword FIRMWARE_BANK + SetWFrame - 1
    .dword FIRMWARE_BANK + GetStructRgn - 1
    .dword FIRMWARE_BANK + GetContentRgn - 1
    .dword FIRMWARE_BANK + GetUpdateRgn - 1
    .dword FIRMWARE_BANK + GetDefProc - 1
    .dword FIRMWARE_BANK + SetDefProc - 1
    .dword FIRMWARE_BANK + GetWControls - 1
    .dword FIRMWARE_BANK + SetOriginMask - 1
    .dword FIRMWARE_BANK + GetInfoRefCon - 1
    .dword FIRMWARE_BANK + SetInfoRefCon - 1
    .dword FIRMWARE_BANK + GetZoomRect - 1
    .dword FIRMWARE_BANK + SetZoomRect - 1
    .dword FIRMWARE_BANK + RefreshDesktop - 1
    .dword FIRMWARE_BANK + InvalRect - 1
    .dword FIRMWARE_BANK + InvalRgn - 1
    .dword FIRMWARE_BANK + ValidRect - 1
    .dword FIRMWARE_BANK + ValidRgn - 1
    .dword FIRMWARE_BANK + GetContentOrigin - 1
    .dword FIRMWARE_BANK + SetContentOrigin - 1
    .dword FIRMWARE_BANK + GetDataSize - 1
    .dword FIRMWARE_BANK + SetDataSize - 1
    .dword FIRMWARE_BANK + GetMaxGrow - 1
    .dword FIRMWARE_BANK + SetMaxGrow - 1
    .dword FIRMWARE_BANK + GetScroll - 1
    .dword FIRMWARE_BANK + SetScroll - 1
    .dword FIRMWARE_BANK + GetPage - 1
    .dword FIRMWARE_BANK + SetPage - 1
    .dword FIRMWARE_BANK + GetContentDraw - 1
    .dword FIRMWARE_BANK + SetContentDraw - 1
    .dword FIRMWARE_BANK + GetInfoDraw - 1
    .dword FIRMWARE_BANK + SetSysWindow - 1
    .dword FIRMWARE_BANK + GetSysWFlag - 1
    .dword FIRMWARE_BANK + StartDrawing - 1
    .dword FIRMWARE_BANK + SetWindowIcons - 1
    .dword FIRMWARE_BANK + GetRectInfo - 1
    .dword FIRMWARE_BANK + StartInfoDrawing - 1
    .dword FIRMWARE_BANK + EndInfoDrawing - 1
    .dword FIRMWARE_BANK + GetFirstWindow - 1
    .dword FIRMWARE_BANK + DragRect - 1
    .dword FIRMWARE_BANK + GDRPrivate - 1
    .dword FIRMWARE_BANK + DrawInfoBar - 1
    .dword FIRMWARE_BANK + WindowGlobal - 1
    .dword FIRMWARE_BANK + SetContentOrigin2 - 1
    .dword FIRMWARE_BANK + GetWindowMgrGlobals - 1
    .dword FIRMWARE_BANK + AlertWindow - 1
    .dword FIRMWARE_BANK + StartFrameDrawing - 1
    .dword FIRMWARE_BANK + EndFrameDrawing - 1
    .dword FIRMWARE_BANK + ResizeWindow - 1
    .dword FIRMWARE_BANK + TaskMasterContent - 1
    .dword FIRMWARE_BANK + TaskMasterKey - 1
    .dword FIRMWARE_BANK + TaskMasterDA - 1
    .dword FIRMWARE_BANK + CompileText - 1
    .dword FIRMWARE_BANK + NewWindow2 - 1
    .dword FIRMWARE_BANK + ErrorWindow - 1

;; WindStartUp: takes half of the Event Manager's direct page, and makes the tool set's block. The desktop is drawn
;; later.
;;
;; Nothing looks at an error of <TOOL_NEW_HANDLE>.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
.proc WindStartUp
    ;; The program's user ID.
    ProgramUser = $09

    jsl IncrementBusyVector
    phd
    tax
    beq Start
    phb
    jmp EndWithWord & $FFFF

    ;; The tool set isn't active yet.
    Start:
    pha
    ldx #TOOL_DO_WINDOWS
    jsl ToolDispatcher
    pld
    tdc
    jsr SetWindowPage
    ldx #$7E

    ;; Clears a word of the direct page.
    ClearWord:
    stz PAGE_FIRST,x
    dex
    bpl ClearWord
    lda ProgramUser,s
    sta ToolUser
    lda #GLOBALS_SIZE
    jsr NewWindowBlock
    sta Work
    stx Work + 2
    lda [Work]
    sta GlobalPointer
    ldy #2
    lda [Work],y
    sta GlobalPointer + 2
    lda #0
    ldy #GLOBALS_SIZE - 2

    ;; Clears a word of the block.
    ClearBlock:
    sta [GlobalPointer],y
    dey
    dey
    bpl ClearBlock

    ; Moving a window paints from the screen to the screen.
    jsr PushScreen
    ldy #GLOBALS_PAINT_SOURCE
    jsr StoreGlobalPointer
    jsr PushScreen
    ldy #GLOBALS_PAINT_TARGET
    jsr StoreGlobalPointer
    jsr PushMovedFrom
    ldy #GLOBALS_PAINT_FROM
    jsr StoreGlobalPointer
    jsr PushMovedTo
    ldy #GLOBALS_PAINT_TO
    jsr StoreGlobalPointer
    ldy #GLOBALS_COLORS
    lda #StandardColors
    sta [GlobalPointer],y
    lda #FIRMWARE_BANK >> 16
    iny
    iny
    sta [GlobalPointer],y
    lda #WindowDefinition
    ldy #GLOBALS_DEFINITION
    sta [GlobalPointer],y
    lda #FIRMWARE_BANK >> 16
    iny
    iny
    sta [GlobalPointer],y
    jsr NewWorkRegion
    sta DesktopRegion
    stx DesktopRegion + 2
    jsr TakeResolution
    phb
    jmp EndWithWord & $FFFF
.endproc

;; Stores the long word that the caller has pushed in the tool set's block.
;; In: Y = its place
.proc StoreGlobalPointer
    plx
    pla
    sta [GlobalPointer],y
    iny
    iny
    pla
    sta [GlobalPointer],y
    phx
    rts
.endproc

;; WindNewRes: has the tool set use the screen's new resolution, and finds the regions of all windows again. It draws
;; nothing.
;; Out: A = 0, carry = clear
.proc WindNewRes
    jsr BeginWindowCall
    jsr KeepPort
    jsr CloseWindowPort
    jsr TakeResolution
    lda FirstWindow
    ldx FirstWindow + 2
    bra CheckWindow

    ;; Has the window's port, its frame and its content be right for the new width.
    NextWindow:
    ldy #GLOBALS_SCREEN
    lda [GlobalPointer],y
    ldy #WINDOW_PORT
    sta [WindowPointer],y
    and #$80
    php
    lda #320
    plp
    beq HasWidth
    asl a

    ;; A has the screen's width.
    HasWidth:
    ldy #WINDOW_BOUNDS_LEFT
    clc
    adc [WindowPointer],y
    ldy #WINDOW_BOUNDS_RIGHT
    sta [WindowPointer],y
    jsr LoadFrame
    ldx #WINDOW_MESSAGE_REGIONS
    jsr SendWindowMessage
    jsr EndFrame
    ldy #WINDOW_NEXT + 2
    lda [WindowPointer],y
    tax
    lda [WindowPointer]

    ;; Goes on with the next window.
    CheckWindow:
    sta WindowPointer
    stx WindowPointer + 2
    ora WindowPointer + 2
    bne NextWindow
    jsr FindVisibleRegions
    jsr RestorePort
    phb
    jmp EndWithNone & $FFFF
.endproc

;; Takes the screen's record, the width of a line, the font of icons and the heights for the resolution, and has the
;; desktop's region be the standard one, and its pattern that or the Message Center's.
.proc TakeResolution
    ;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above the base line.
    FontAscent = $DE

    ;; The lines below it.
    FontDescent = $E0

    jsr KeepPort
    jsr OpenWindowPort
    jsr PushScreen
    ldx #TOOL_GET_PORT_LOC
    jsl ToolDispatcher
    jsr PushPicture
    ldx #TOOL_GET_PORT_LOC
    jsl ToolDispatcher
    ldy #GLOBALS_SCREEN - 1
    lda [GlobalPointer],y
    and #$8000
    ldy #GLOBALS_SCREEN_640
    sta [GlobalPointer],y
    tay
    bne Is640
    ldx #1
    lda #NarrowWindowIcons & $FFFF
    ldy #$B0
    bra Store

    ;; The screen has 640 columns.
    Is640:
    ldx #2
    lda #WideWindowIcons & $FFFF
    ldy #$D0

    ;; Y has the color of the pattern.
    Store:
    sty DesktopPattern
    ldy #DESKTOP_COLOR
    sty DesktopPattern + 2
    ldy #GLOBALS_ICON_FONT
    sta [GlobalPointer],y
    lda #FIRMWARE_BANK >> 16
    iny
    iny
    sta [GlobalPointer],y
    ldy #GLOBALS_LINE_WIDTH
    txa
    sta [GlobalPointer],y
    jsr PushIconFont
    pla
    ldy #GLOBALS_ICONS
    sta [GlobalPointer],y
    pla
    iny
    iny
    sta [GlobalPointer],y
    pei (DesktopRegion + 2)
    pei (DesktopRegion)
    jsr PushScreenBox
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    jsr PushWork
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    lda FontAscent
    clc
    adc #3
    ldy #GLOBALS_TITLE_BASE
    sta [GlobalPointer],y
    clc
    adc FontDescent
    adc #2
    ldy #GLOBALS_TITLE_HEIGHT
    sta [GlobalPointer],y
    pha
    pha
    ldx #TOOL_GET_FONT_ID
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_GET_FONT
    jsl ToolDispatcher
    ldy #GLOBALS_ICONS + 2
    lda [GlobalPointer],y
    pha
    dey
    dey
    lda [GlobalPointer],y
    pha
    ldx #TOOL_SET_FONT
    jsl ToolDispatcher
    pea ICON_CLOSE
    jsr PushOtherBox
    ldx #TOOL_CHAR_BOUNDS
    jsl ToolDispatcher
    lda OtherBottom
    sec
    sbc OtherTop
    ldy #GLOBALS_ICON_HEIGHT
    sta [GlobalPointer],y
    lda OtherRight
    sec
    sbc OtherLeft
    ldy #GLOBALS_ICON_WIDTH
    sta [GlobalPointer],y
    ldx #TOOL_SET_FONT
    jsl ToolDispatcher
    ldx #TOOL_SET_FONT_ID
    jsl ToolDispatcher
    pea DESKTOP_START
    pha
    pha
    ldx #TOOL_DESKTOP
    jsl ToolDispatcher
    brl RestorePort
.endproc

;; WindStatus: puts a number that isn't 0 in the caller's result for an active tool set.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
.proc WindStatus
    ;; The caller's result.
    Result = $07

    tax
    beq StoreResult
    lda #WINDOW_ACTIVE

    ;; Stores the result.
    StoreResult:
    sta Result,s
    brl WindBootInit
.endproc

;; WindReset: takes the tool set's work area away.
;; Out: A = 0, carry = clear
.proc WindReset
    jsl IncrementBusyVector
    phd
    bra WindShutDown::EndArea
.endproc

;; WindShutDown: closes all windows, draws the desktop, and frees the tool set's blocks.
;;
;; The windows aren't visible any more before they are closed, so that no other is drawn again.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
.proc WindShutDown
    cmp #0
    bne IsActive
    clc
    rtl

    ;; The tool set is active.
    IsActive:
    jsl IncrementBusyVector
    phd
    tcd
    bra CheckWindow

    ;; Closes the first window.
    CloseOne:
    lda FirstWindow
    jsr ToWindowPointer
    phx
    pha
    ldy #WINDOW_FRAME
    lda [FirstWindow],y
    and #$FFFF - FRAME_VISIBLE
    sta [FirstWindow],y
    ldx #TOOL_CLOSE_WINDOW
    jsl ToolDispatcher

    ;; Is there another?
    CheckWindow:
    lda FirstWindow + 2
    tax
    ora FirstWindow
    bne CloseOne
    pea FIRMWARE_BANK >> 16
    pea ScreenRectangle
    ldx #TOOL_REFRESH_DESKTOP
    jsl ToolDispatcher
    jsr PushDesktopRegion
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher
    jsr CloseWindowPort
    ldx #TOOL_CTL_RESET
    jsl ToolDispatcher
    pha
    pha
    pei (GlobalPointer + 2)
    pei (GlobalPointer)
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Has 0 be the work area.
    EndArea:
    lda #0
    jsr SetWindowPage
    phb
    jmp EndWithNone & $FFFF
.endproc

;; The rectangle of a screen of 640 columns.
ScreenRectangle:
    .word 0, 0, 200, 640

;; Has a direct page be the tool set's work area.
;; In: A = the page, or 0
.proc SetWindowPage
    ldx #0
    phx
    pea WINDOW_TOOL_SET
    phx
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    rts
.endproc
