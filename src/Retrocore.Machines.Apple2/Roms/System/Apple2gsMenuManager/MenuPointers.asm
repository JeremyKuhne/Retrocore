; retrocore: style=strict
;; The routines that find a menu, lock the records, use the menu bar's port, and take its colors.

;; Finds the first menu of the menu bar, in <FindMenu>.
.proc FindFirstMenu
    lda #0
.endproc

;; Finds a menu of the menu bar, and loads the pointer to its record.
;; In: A = its ID, 0 for the first
;; Out: MenuHandle = its handle, MenuPointer = the pointer to its record, zero = set if there is none
.proc FindMenu
    tax
    beq Find
    ldx #3

    ;; X is not 0 to go on with the menu itself, and 0 for the first.
    Find:
    jsr LookForMenu
    brl LoadMenuPointer
.endproc

;; Looks for a menu in the menu bar's list.
;; In: A = its ID, X = 0 for the first menu
.proc LookForMenu
    ;; X at the entry.
    Kind = $01

    ;; The menu's ID.
    MenuNumber = $03

    pha
    phx
    lda #MENU_BAR_MENUS
    sta ListPlace
    bra GoOn

    ;; Is it this one?
    CheckMenu:
    lda Kind,s
    beq Exit
    lda [MenuPointer]
    cmp MenuNumber,s
    beq Found

    ;; Goes to the next menu.
    GoOn:
    jsr NextMenu
    bne CheckMenu

    ;; <NextMenu> has gone past it: goes back.
    Found:
    lda Kind,s
    beq Exit
    cmp #3
    beq Exit
    dey
    dey
    dey
    dey
    cpy #MENU_BAR_MENUS
    bcc Exit
    sty ListPlace
    brl NextMenu

    ;; Returns.
    Exit:
    pla
    pla
    rts
.endproc

;; Has the call's menu bar be the current one, or the system menu bar for 0.
.proc TakeBarParameter
    ;; The call's parameter, behind this routine's return address.
    BarReference = $0C

    lda BarReference,s
    sta BarHandle
    lda BarReference + 2,s
    sta BarHandle + 2
    ora BarHandle
    bne UseSystemBar::Exit
.endproc

;; Has the system menu bar be the current one.
.proc UseSystemBar
    lda SystemBar
    sta BarHandle
    lda SystemBar + 2
    sta BarHandle + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Locks the menu bar's record and its menus, and has <BarPointer> point to the record.
;; Out: zero = set if there is no menu bar
.proc LockBar
    lda BarHandle + 1
    beq Exit
    ldy #HANDLE_ATTRIBUTES
    lda [BarHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [BarHandle],y
    dey
    dey
    lda [BarHandle],y
    sta BarPointer + 2
    lda [BarHandle]
    sta BarPointer
    pei (ListPlace)
    pei (MenuHandle + 2)
    pei (MenuHandle)
    lda #MENU_BAR_MENUS
    sta ListPlace
    bra GoOn

    ;; Locks a menu.
    LockNext:
    jsr LockMenu

    ;; Goes to the next one.
    GoOn:
    jsr NextMenu
    bne LockNext
    pla
    sta MenuHandle
    pla
    sta MenuHandle + 2
    pla
    sta ListPlace
    lda BarHandle + 1

    ;; Returns.
    Exit:
    rts
.endproc

;; Unlocks the menu bar's record and its menus.
.proc UnlockBar
    lda BarHandle + 1
    beq Exit
    pei (ListPlace)
    pei (MenuHandle + 2)
    pei (MenuHandle)
    lda #MENU_BAR_MENUS
    sta ListPlace
    bra GoOn

    ;; Unlocks a menu.
    UnlockNext:
    jsr UnlockMenu

    ;; Goes to the next one.
    GoOn:
    jsr NextMenu
    bne UnlockNext
    pla
    sta MenuHandle
    pla
    sta MenuHandle + 2
    pla
    sta ListPlace
    ldy #HANDLE_ATTRIBUTES
    lda [BarHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [BarHandle],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Locks a menu's record. One that has another attribute stays as it is.
.proc LockMenu
    ldy #HANDLE_ATTRIBUTES
    lda [MenuHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    bne Exit
    lda [MenuHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [MenuHandle],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Unlocks a menu's record, unless it has other attributes.
.proc UnlockMenu
    ldy #HANDLE_ATTRIBUTES
    lda [MenuHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    bne Exit
    lda [MenuHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [MenuHandle],y

    ;; Returns.
    Exit:
    rts
.endproc

;; Loads the pointer to the menu's record from its handle.
;; Out: MenuPointer = the pointer, zero = set for the handle 0, with A's low byte in MenuPointer
.proc LoadMenuPointer
    ldx MenuHandle + 1
    beq Store
    ldy #HANDLE_BLOCK + 1
    lda [MenuHandle],y
    tax
    lda [MenuHandle]

    ;; A and X have the low and the high two bytes of the pointer.
    Store:
    sta MenuPointer
    stx MenuPointer + 1
    txa
    rts
.endproc

;; Has the menu bar's port be the port. For a menu bar in a window the port stays.
.proc UseBarPort
    ldy #MENU_BAR_PORT + 2
    lda [BarPointer],y
    bmi Exit
    jsr KeepMenuPort
    ldy #MENU_BAR_PORT + 2
    lda [BarPointer],y
    pha
    dey
    dey
    lda [BarPointer],y
    pha
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Keeps the pointer to the port, for <RestoreMenuPort>. Only the first of several calls does.
.proc KeepMenuPort
    inc KeptPortCount
    lda KeptMenuPort
    ora KeptMenuPort + 2
    bne Exit
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    sta KeptMenuPort
    pla
    sta KeptMenuPort + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the port from before the first <KeepMenuPort> be the port again, at the end of the last.
.proc RestoreMenuPort
    lda KeptMenuPort
    tay
    ora KeptMenuPort + 2
    beq Exit
    dec KeptPortCount
    bne Exit
    pei (KeptMenuPort + 2)
    phy
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    stz KeptMenuPort
    stz KeptMenuPort + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Takes the menu bar's colors to <NormalColors>, <SelectedColors> and <OutlineColors>. An extended control can have
;; them in a resource or behind a handle.
.proc TakeBarColors
    ;; The pointer to the color table.
    ColorPointer = $EA

    ldy #MENU_BAR_COLORS
    lda [BarPointer],y
    sta ColorPointer
    iny
    iny
    lda [BarPointer],y
    sta ColorPointer + 2
    ora ColorPointer
    bne HasTable
    lda #StandardBarColors & $FFFF
    sta ColorPointer
    lda #FIRMWARE_BANK >> 16
    sta ColorPointer + 2
    bra CopyColors

    ;; The bar has its own table.
    HasTable:
    ldy #MENU_BAR_PROCEDURE + 2
    lda [BarPointer],y
    bpl CopyColors
    ldy #MENU_BAR_MORE_FLAGS
    lda [BarPointer],y
    and #COLORS_KIND_MASK
    beq CopyColors
    bit #COLORS_HANDLE
    bne FromHandle
    pha
    pha
    pea RESOURCE_CONTROL_COLORS
    lda ColorPointer + 2
    pha
    lda ColorPointer
    pha
    ldx #TOOL_CM_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta ColorPointer
    pla
    sta ColorPointer + 2

    ;; The variable has a handle.
    FromHandle:
    ldy #2
    lda [ColorPointer],y
    tax
    lda [ColorPointer]
    sta ColorPointer
    stx ColorPointer + 2

    ;; Copies the three words.
    CopyColors:
    ldy #4

    ;; Copies one.
    CopyWord:
    lda [ColorPointer],y
    tyx
    sta NormalColors,x
    dey
    dey
    bpl CopyWord
    rts
.endproc
