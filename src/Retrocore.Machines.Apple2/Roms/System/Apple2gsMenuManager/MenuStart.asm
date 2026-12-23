; retrocore: style=strict
;; The Menu Manager's table of functions, and the calls that start and end it.

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
MenuFunctions:
    .dword (UnusedMenuCall - MenuFunctions) / 4
    .dword FIRMWARE_BANK + MenuBootInit - 1
    .dword FIRMWARE_BANK + MenuStartUp - 1
    .dword FIRMWARE_BANK + MenuShutDown - 1
    .dword FIRMWARE_BANK + MenuVersion - 1
    .dword FIRMWARE_BANK + MenuReset - 1
    .dword FIRMWARE_BANK + MenuStatus - 1
    .dword FIRMWARE_BANK + MenuBootInit - 1
    .dword FIRMWARE_BANK + MenuBootInit - 1
    .dword FIRMWARE_BANK + MenuKey - 1
    .dword FIRMWARE_BANK + GetMenuBar - 1
    .dword FIRMWARE_BANK + MenuRefresh - 1
    .dword FIRMWARE_BANK + FlashMenuBar - 1
    .dword FIRMWARE_BANK + InsertMenu - 1
    .dword FIRMWARE_BANK + DeleteMenu - 1
    .dword FIRMWARE_BANK + InsertMItem - 1
    .dword FIRMWARE_BANK + DeleteMItem - 1
    .dword FIRMWARE_BANK + GetSysBar - 1
    .dword FIRMWARE_BANK + SetSysBar - 1
    .dword FIRMWARE_BANK + FixMenuBar - 1
    .dword FIRMWARE_BANK + CountMItems - 1
    .dword FIRMWARE_BANK + NewMenuBar - 1
    .dword FIRMWARE_BANK + GetMHandle - 1
    .dword FIRMWARE_BANK + SetBarColors - 1
    .dword FIRMWARE_BANK + GetBarColors - 1
    .dword FIRMWARE_BANK + SetMTitleStart - 1
    .dword FIRMWARE_BANK + GetMTitleStart - 1
    .dword FIRMWARE_BANK + GetMenuMgrPort - 1
    .dword FIRMWARE_BANK + CalcMenuSize - 1
    .dword FIRMWARE_BANK + SetMTitleWidth - 1
    .dword FIRMWARE_BANK + GetMTitleWidth - 1
    .dword FIRMWARE_BANK + SetMenuFlag - 1
    .dword FIRMWARE_BANK + GetMenuFlag - 1
    .dword FIRMWARE_BANK + SetMenuTitle - 1
    .dword FIRMWARE_BANK + GetMenuTitle - 1
    .dword FIRMWARE_BANK + MenuGlobal - 1
    .dword FIRMWARE_BANK + SetMItem - 1
    .dword FIRMWARE_BANK + GetMItem - 1
    .dword FIRMWARE_BANK + SetMItemFlag - 1
    .dword FIRMWARE_BANK + GetMItemFlag - 1
    .dword FIRMWARE_BANK + SetMItemBlink - 1
    .dword FIRMWARE_BANK + MenuNewRes - 1
    .dword FIRMWARE_BANK + DrawMenuBar - 1
    .dword FIRMWARE_BANK + MenuSelect - 1
    .dword FIRMWARE_BANK + HiliteMenu - 1
    .dword FIRMWARE_BANK + NewMenu - 1
    .dword FIRMWARE_BANK + DisposeMenu - 1
    .dword FIRMWARE_BANK + InitPalette - 1
    .dword FIRMWARE_BANK + EnableMItem - 1
    .dword FIRMWARE_BANK + DisableMItem - 1
    .dword FIRMWARE_BANK + CheckMItem - 1
    .dword FIRMWARE_BANK + SetMItemMark - 1
    .dword FIRMWARE_BANK + GetMItemMark - 1
    .dword FIRMWARE_BANK + SetMItemStyle - 1
    .dword FIRMWARE_BANK + GetMItemStyle - 1
    .dword FIRMWARE_BANK + SetMenuID - 1
    .dword FIRMWARE_BANK + SetMItemID - 1
    .dword FIRMWARE_BANK + SetMenuBar - 1
    .dword FIRMWARE_BANK + SetMItemName - 1
    .dword FIRMWARE_BANK + GetPopUpDefProc - 1
    .dword FIRMWARE_BANK + PopUpMenuSelect - 1
    .dword FIRMWARE_BANK + UnusedMenuCall - 1
    .dword FIRMWARE_BANK + NewMenu2 - 1
    .dword FIRMWARE_BANK + InsertMItem2 - 1
    .dword FIRMWARE_BANK + SetMenuTitle2 - 1
    .dword FIRMWARE_BANK + SetMItem2 - 1
    .dword FIRMWARE_BANK + SetMItemName2 - 1
    .dword FIRMWARE_BANK + NewMenuBar2 - 1
    .dword FIRMWARE_BANK + GetTitleOfMenu - 1
    .dword FIRMWARE_BANK + HideMenuBar - 1
    .dword FIRMWARE_BANK + ShowMenuBar - 1

;; The call $3D0F, which the *Toolbox Reference* doesn't have: does nothing.
.proc UnusedMenuCall
    rtl
.endproc

;; MenuStartUp: takes a direct page, makes the tool set's block and the system menu bar, and draws the bar.
;;
;; Nothing looks at an error of <TOOL_NEW_HANDLE>. An active tool set gives <ERROR_MENU_STARTED>.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0 or the error, carry = set with one
.proc MenuStartUp
    ;; The direct page for the tool set.
    ProgramPage = $07

    ;; The program's user ID.
    ProgramUser = $0C

    ;; The place in the table.
    KeptIndex = $EA

    cmp #0
    beq Start
    jsl IncrementBusyVector
    ldy #ERROR_MENU_STARTED
    phd
    phb
    brl EndWithLongAndError

    ;; The tool set isn't active yet.
    Start:
    lda ProgramPage,s
    jsr BeginMenuCall
    pea 0
    pea MENU_TOOL_SET
    pea 0
    phd
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    ldx #$FE

    ;; Clears a word of the direct page.
    ClearPage:
    stz MenuBlock,x
    dex
    bpl ClearPage
    lda ProgramUser,s
    sta MenuUser
    ldy MenuUser
    lda #GLOBALS_SIZE
    jsr NewFixedBlock
    sta MenuBlock
    stx MenuBlock + 2
    ldy #HANDLE_BLOCK + 2
    lda [MenuBlock],y
    tay
    lda [MenuBlock]
    sta MenuBlock
    sty MenuBlock + 2
    sep #%00100000
    .a8
    ldy #GLOBALS_SIZE - 1
    lda #0

    ;; Clears a byte of the block's end.
    ClearBlock:
    sta [MenuBlock],y
    dey
    cpy #FirstMenuGlobalsEnd - FirstMenuGlobals - 1
    bne ClearBlock

    ;; Copies a byte of its start.
    CopyStart:
    lda a:FirstMenuGlobals,y
    sta [MenuBlock],y
    dey
    bpl CopyStart
    rep #%00100000
    .a16
    ldx #MenuPointerPlaces - MenuPointerValues - 2

    ;; Stores the next pointer of <MenuPointerValues>.
    NextPointer:
    lda a:MenuPointerValues,x
    bpl InBlock
    and #$FFFF - POINTER_IN_PAGE
    pha
    tdc
    clc
    adc 1,s
    ply
    ldy #0
    bra StorePointer

    ;; It is one to a place in the block.
    InBlock:
    ldy MenuBlock + 2
    lda MenuBlock
    clc
    adc a:MenuPointerValues,x
    bcc StorePointer
    iny

    ;; The stack has the pointer.
    StorePointer:
    phy
    pha
    lda a:MenuPointerPlaces,x
    bpl StoreInBlock
    stx KeptIndex
    and #$FFFF - POINTER_IN_PAGE
    tax
    pla
    sta MenuBlock,x
    pla
    sta MenuBlock + 2,x
    ldx KeptIndex
    bra CheckPointer

    ;; Its place is in the block.
    StoreInBlock:
    tay
    pla
    sta [MenuBlock],y
    iny
    iny
    pla
    sta [MenuBlock],y

    ;; Is there another?
    CheckPointer:
    dex
    dex
    bpl NextPointer
    pha
    pha

    ; The table of the lines' addresses.
    pea 1
    ldx #TOOL_GET_ADDRESS
    jsl ToolDispatcher
    pla
    sta LineAddresses
    pla
    sta LineAddresses + 2
    jsr OpenMenuScreen
    lda #STANDARD_BLINKS
    sta BlinkCount
    pha
    pha
    lda #0
    pha
    pha
    ldx #TOOL_NEW_MENU_BAR
    jsl ToolDispatcher
    pla
    sta SystemBar
    pla
    sta SystemBar + 2
    jsr UseSystemBar
    ldx #TOOL_DRAW_MENU_BAR
    jsl ToolDispatcher
    brl EndWithLong
.endproc

;; The pointers that <MenuStartUp> stores: a place in the tool set's block, or one in the direct page with
;; <POINTER_IN_PAGE>.
MenuPointerValues:
    .word GLOBALS_SCREEN, GLOBALS_SAVED, POINTER_IN_PAGE + $C4, POINTER_IN_PAGE + $C0
    .word GLOBALS_SAVED, GLOBALS_SCREEN, GLOBALS_SAVED + 8, POINTER_IN_PAGE + $BC, GLOBALS_LOGO_PIXELS

;; Where they go. Only the last one is used: the others are the parameters for painting pixels in <UnusedPaint>.
MenuPointerPlaces:
    .word POINTER_IN_PAGE + UnusedPaint, POINTER_IN_PAGE + UnusedPaint + 4, POINTER_IN_PAGE + UnusedPaint + 8
    .word POINTER_IN_PAGE + UnusedPaint + 12, POINTER_IN_PAGE + UnusedPaint + 22, POINTER_IN_PAGE + UnusedPaint + 26
    .word POINTER_IN_PAGE + UnusedPaint + 30, POINTER_IN_PAGE + UnusedPaint + 34, GLOBALS_LOGO_POINTER

;; MenuStatus: puts a number that isn't 0 in the caller's result for an active tool set, and goes on in
;; <MenuBootInit>.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
.proc MenuStatus
    ;; The caller's result.
    Result = $07

    tax
    beq StoreResult
    lda #MENU_ACTIVE

    ;; Stores the result.
    StoreResult:
    sta Result,s
.endproc

;; <MenuBootInit>, and the end of calls that don't use the direct page.
;; Out: A = 0, carry = clear
.proc MenuBootInit
    lda #0
    clc
    rtl
.endproc

;; MenuReset: takes the tool set's work area away.
;; Out: A = 0, carry = clear
.proc MenuReset
    jsr BeginMenuCall
    brl MenuShutDown::ClearArea
.endproc

;; MenuShutDown: frees the menus of the system menu bar, the bar and the tool set's block.
;;
;; The caches of the menus aren't freed.
;; In: A = the tool set's work area, 0 if it hasn't started
;; Out: A = 0, carry = clear
.proc MenuShutDown
    cmp #0
    bne IsActive
    clc
    rtl

    ;; The tool set is active.
    IsActive:
    jsr BeginMenuCall
    lda SystemBar + 1
    beq DisposeBlock
    jsr UseSystemBar
    jsr LockBar
    ldy #MENU_BAR_MENUS

    ;; Frees the next menu.
    DisposeNext:
    lda [BarPointer],y
    sta WorkPointer
    iny
    iny
    lda [BarPointer],y
    tax
    iny
    iny
    ora WorkPointer
    beq DisposeBar
    phy
    phx
    pei (WorkPointer)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    ply
    bra DisposeNext

    ;; Frees the bar's record.
    DisposeBar:
    pei (SystemBar + 2)
    pei (SystemBar)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Frees the block.
    DisposeBlock:
    jsr CloseMenuPort
    pha
    pha
    pei (MenuBlock + 2)
    pei (MenuBlock)
    ldx #TOOL_FIND_HANDLE
    jsl ToolDispatcher
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Has 0 be the work area.
    ClearArea:
    lda #0
    pha
    pea MENU_TOOL_SET
    pha
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    brl EndWithNone
.endproc

;; MenuNewRes: has the tool set use the screen's new resolution, and draws the system menu bar again.
;;
;; For a bar that isn't visible, the desktop and the colors of the lines stay as they are, and nothing is drawn.
;; Out: A = 0, carry = clear
.proc MenuNewRes
    jsr BeginMenuCall
    lda SystemBar + 1
    beq Exit
    jsr UseSystemBar
    jsr LockBar
    ldy #MENU_BAR_FLAGS
    lda [BarPointer],y
    and #MENU_BAR_INVISIBLE
    sta WorkFlag
    jsr CloseMenuPort
    jsr OpenMenuScreen
    lda SystemBar + 1
    beq Exit
    jsr UseSystemBar
    jsr LockBar
    jsr DisposeAllCaches
    lda #320
    ldy #MENU_BAR_RIGHT
    ldx Is640Columns
    beq HasWidth
    asl a

    ;; A has the screen's width.
    HasWidth:
    sta [BarPointer],y
    ldx #TOOL_DRAW_MENU_BAR
    jsl ToolDispatcher
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithNone
.endproc

;; MenuGlobal: sets or clears bits of the tool set's flags, and gives the flags.
;; Out: A = 0, carry = clear
.proc MenuGlobal
    ;; The bits to set, or with bit 15 the bits to keep. The result has all flags.
    Flags = $0A

    ;; The caller's result.
    Result = $0C

    jsr BeginMenuCall
    lda Flags,s
    bpl SetBits
    and GlobalFlags
    bra StoreFlags

    ;; The bits are to be set.
    SetBits:
    ora GlobalFlags

    ;; Stores the flags.
    StoreFlags:
    sta GlobalFlags
    sta Result,s
    brl EndWithWord
.endproc

;; Opens the tool set's port and takes the screen's width, the colors' mode and the size of the text for the
;; resolution. If <WorkFlag> is 0, the colors of the lines are set and the desktop loses the menu bar's place.
.proc OpenMenuScreen
    ;; The handle of the region of the menu bar.
    BarRegion = $EA

    jsr KeepMenuPort
    jsr PushMenuPort
    ldx #TOOL_OPEN_PORT
    jsl ToolDispatcher
    pea MODE_TEXT_ON_COLOR
    ldx #TOOL_SET_TEXT_MODE
    jsl ToolDispatcher
    jsr PushScreenRecord
    ldx #TOOL_GET_PORT_LOC
    jsl ToolDispatcher
    stz LineWidth
    inc LineWidth
    stz Is640Columns
    lda #0
    ldy #GLOBALS_SCREEN
    sta [MenuBlock],y
    ldy #GLOBALS_SAVED
    sta [MenuBlock],y
    ldy #GLOBALS_LOGO
    sta [MenuBlock],y
    lda #8
    ldy #GLOBALS_LOGO_BYTES
    sta [MenuBlock],y
    lda ScreenWidth
    ldy #GLOBALS_BAR_RIGHT
    sta [MenuBlock],y
    ldy #GLOBALS_SCREEN_RIGHT
    sta [MenuBlock],y
    cmp #320
    beq HasMode
    inc LineWidth
    inc Is640Columns
    lda #MODE_640
    ldy #GLOBALS_SCREEN
    sta [MenuBlock],y
    ldy #GLOBALS_SAVED
    sta [MenuBlock],y
    ldy #GLOBALS_LOGO
    sta [MenuBlock],y
    lda #4
    ldy #GLOBALS_LOGO_BYTES
    sta [MenuBlock],y

    ;; The records have the mode.
    HasMode:
    pea 0
    pea 'W'
    ldx #TOOL_CHAR_WIDTH
    jsl ToolDispatcher
    pla
    sta LetterWidth
    lda #ItemHeight
    jsr PushVariable
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    lda TextDescent
    clc
    adc #2
    sta TextDescent
    clc
    adc ItemHeight
    adc #2
    sta ItemHeight
    inc a
    ldy #GLOBALS_BAR_BOTTOM
    sta [MenuBlock],y
    lda WorkFlag
    bne Exit
    ldx #TOOL_INIT_PALETTE
    jsl ToolDispatcher
    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    lda 1,s
    sta BarRegion
    lda 3,s
    sta BarRegion + 2
    jsr PushBarRectangle
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    pea DESKTOP_REMOVE
    pei (BarRegion + 2)
    pei (BarRegion)
    ldx #TOOL_DESKTOP
    jsl ToolDispatcher
    bcc DisposeRegion
    pla
    pla
    pla

    ;; The region isn't needed any more.
    DisposeRegion:
    pei (BarRegion + 2)
    pei (BarRegion)
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher

    ;; Has the old port again.
    Exit:
    jsr RestoreMenuPort
    rts
.endproc

;; InitPalette: has lines 2 to 9 of the screen have the color tables 1 to 6, whose color 1 makes the stripes of
;; the apple in the menu bar.
;; Out: A = 0, carry = clear
.proc InitPalette
    jsr BeginMenuCall
    ldx #LogoLineTablesEnd - LogoLineTables - 1

    ;; The next line.
    NextLine:
    phx
    lda a:LogoLineTables,x
    ldy #GLOBALS_SCREEN
    ora [MenuBlock],y
    and #$00FF
    inx
    inx
    phx
    pha
    ldx #TOOL_SET_SCB
    jsl ToolDispatcher
    plx
    dex
    bpl NextLine
    pea 0
    jsr PushLineColors
    ldx #TOOL_GET_COLOR_TABLE
    jsl ToolDispatcher
    ldx #6
    ldy #LogoLineTables - LogoColors - 2

    ;; Sets the next color table.
    NextTable:
    phx
    phy
    lda a:LogoColors,y
    ldy #GLOBALS_LINE_COLORS + 2
    sta [MenuBlock],y
    ldy Is640Columns
    beq SetTable
    ldy #GLOBALS_LINE_COLORS + 10
    sta [MenuBlock],y
    ldy #GLOBALS_LINE_COLORS + 18
    sta [MenuBlock],y
    ldy #GLOBALS_LINE_COLORS + 26
    sta [MenuBlock],y

    ;; The table has the color.
    SetTable:
    phx
    jsr PushLineColors
    ldx #TOOL_SET_COLOR_TABLE
    jsl ToolDispatcher
    ply
    plx
    dey
    dey
    dex
    bne NextTable
    brl EndWithNone
.endproc

;; MenuVersion: gives the tool set's version.
;; Out: A = 0, carry = clear
.proc MenuVersion
    ;; The caller's result.
    Result = $07

    lda #MENU_VERSION
    sta Result,s
    brl MenuBootInit
.endproc

;; GetMenuMgrPort: gives the pointer to the tool set's port.
;; Out: A = 0, carry = clear
.proc GetMenuMgrPort
    jsr BeginMenuCall
    jsr PushMenuPort
    pla
    sta 12,s
    pla
    sta 12,s
    brl EndWithNone
.endproc
