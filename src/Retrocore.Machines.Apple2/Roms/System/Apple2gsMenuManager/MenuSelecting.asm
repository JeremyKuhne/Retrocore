; retrocore: style=strict
;; The calls that have the user choose an item, by the mouse and by a key.

;; MenuSelect: follows the mouse in the menus, and puts the chosen item in the task record.
;;
;; An event other than the button going down opens a menu only in the first lines of a bar with <MENU_BAR_VALUE>.
;; Out: A = 0, carry = clear
.proc MenuSelect
    jsr BeginMenuCall
    jsr TakeBarParameter
    jsr LockBar
    beq Exit
    jsr LoadTaskRecord
    ldy #EVENT_PLACE
    lda [LoadTaskRecord::EventPointer],y
    sta PointLine
    iny
    iny
    lda [LoadTaskRecord::EventPointer],y
    sta PointColumn
    jsr UseBarPort
    jsr PushMouse
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    jsr IsMouseInBar
    beq Nothing
    ldx #0
    ldy #EVENT_KIND
    lda [LoadTaskRecord::EventPointer],y
    cmp #EVENT_BUTTON_DOWN
    beq Track
    ldy #MENU_BAR_VALUE
    lda [BarPointer],y
    beq Nothing
    ldy #MENU_BAR_TOP
    clc
    adc [BarPointer],y
    cmp PointLine
    bcs WithoutButton

    ;; No menu is open.
    Nothing:
    stz PointLine
    stz PointColumn
    bra StoreResult

    ;; The menus open without the button.
    WithoutButton:
    ldx #2

    ;; Follows the mouse.
    Track:
    jsr TrackMenus

    ;; Stores the IDs.
    StoreResult:
    jsr LoadTaskRecord
    ldy #TASK_RECORD_DATA
    lda PointLine
    sta [LoadTaskRecord::EventPointer],y
    iny
    iny
    lda PointColumn
    sta [LoadTaskRecord::EventPointer],y
    jsr RestoreMenuPort
    jsr UnlockBar

    ;; Ends the call.
    Exit:
    brl EndWithTwoLongs
.endproc

;; Takes the pointer to the task record from the call's parameters.
.proc LoadTaskRecord
    ;; The call's parameter, behind this routine's return address.
    RecordReference = $10

    ;; The pointer to the task record.
    EventPointer = $EA

    lda RecordReference,s
    sta EventPointer
    lda RecordReference + 2,s
    sta EventPointer + 2
    rts
.endproc

;; MenuKey: puts the item in the task record that the key of the event belongs to. The Apple key has to be down.
;;
;; The first character of all items is looked at first, and then the other one.
;; Out: A = 0, carry = clear
.proc MenuKey
    jsr BeginMenuCall
    jsr TakeBarParameter
    jsr LockBar
    beq MenuSelect::Exit
    jsr LoadTaskRecord
    stz PointLine
    stz PointColumn
    ldy #EVENT_MODIFIERS
    lda [LoadTaskRecord::EventPointer],y
    and #MODIFIER_APPLE_KEY
    beq MenuSelect::StoreResult
    ldy #EVENT_MESSAGE
    lda [LoadTaskRecord::EventPointer],y
    sta FindItemByKey::PressedKey
    lda #ITEM_KEYS
    sta FindItemByKey::KeyPlace
    jsr FindItemByKey
    bcs Found
    inc FindItemByKey::KeyPlace
    jsr FindItemByKey
    bcc MenuSelect::StoreResult

    ;; The item is there, but is it disabled?
    Found:
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #ITEM_FLAG_DISABLED + ITEM_FLAG_HIDDEN
    bne MenuSelect::StoreResult
    jsr TakeItemResult
    pea HIGHLIGHTED + 1
    pei (PointColumn)
    ldx #TOOL_HILITE_MENU
    jsl ToolDispatcher
    bra MenuSelect::StoreResult
.endproc

;; Looks in the menus that are visible and not disabled for the item with a key.
;; Out: ItemPointer = the item, carry = set if there is one
.proc FindItemByKey
    ;; The place of the character in an item's record.
    KeyPlace = $EA

    ;; The key's character.
    PressedKey = $EE

    jsr FindFirstMenu
    beq NotFound

    ;; May the menu be looked at?
    CheckMenu:
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_DISABLED + MENU_FLAG_CUSTOM + MENU_FLAG_INVISIBLE
    bne NextOne
    jsr FirstItem
    beq NextOne

    ;; Has the item the key?
    CheckItem:
    ldy KeyPlace
    lda [ItemPointer],y
    and #$00FF
    cmp PressedKey
    beq Exit
    jsr NextItem
    bne CheckItem

    ;; Goes on with the next menu.
    NextOne:
    jsr NextMenu
    bne CheckMenu

    ;; There is no such item.
    NotFound:
    clc

    ;; Returns.
    Exit:
    rts
.endproc

;; Is the mouse in the menu bar?
;; Out: A = not 0 if it is
.proc IsMouseInBar
    ldx BarPointer + 2
    lda BarPointer
    clc
    adc #MENU_BAR_TOP
    bcc IsMouseIn
    inx
.endproc

;; Is the mouse in a rectangle?
;; In: A = the low word of the pointer to it, X = the high word
;; Out: A = not 0 if it is
.proc IsMouseIn
    tay
    pha
    pea 0
    tdc
    clc
    adc #PointLine
    pha
    phx
    phy
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    pla
    rts
.endproc

;; MenuRefresh: takes the program's routine for drawing the screen where a menu was, for a program without the Window
;; Manager.
;;
;; The parameter starts one byte later, so that <CloseMenu> goes to an address that is made of a byte of the return
;; address and the first two bytes of the routine's.
;; Out: A = 0, carry = clear
.proc MenuRefresh
    ;; A byte of the return address, and three of the parameter.
    Misplaced = $09

    jsr BeginMenuCall
    lda Misplaced,s
    sta RefreshRoutine
    lda Misplaced + 2,s
    sta RefreshRoutine + 2
    brl EndWithLong
.endproc

;; Has the pen have a color.
;; In: A = the color, in bits 4 to 7
.proc SetPenColor
    jsr PushColorPattern
    ldx #TOOL_SET_PEN_PAT
    jsl ToolDispatcher
    rts
.endproc
