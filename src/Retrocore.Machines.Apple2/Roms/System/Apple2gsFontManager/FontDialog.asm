; retrocore: style=strict
;; The dialog in which the user chooses a font.

;; ChooseFont: shows a dialog to choose a font's family, style and size, and installs the font. The caller's result is
;; its ID, or 0 if the user cancels.
;; Out: A = the error or 0, carry = set for an error
.proc ChooseFont
    ;; <CHOOSE_BASE> for base families only.
    Choose = $09

    ;; The family to start with, 0 for the system font's.
    Family = $0B

    ;; The style to start with, and in the high byte the size.
    Style = $0D

    ;; The ID of the font that was chosen.
    Result = $0F

    phd
    tcd
    jsr LockArea
    stz Cancelled
    jsr MakeMembers
    bcc Start
    jmp FailWithThreeWords

    ;; The members for the families are there.
    Start:
    lda Family,s
    tay
    lda Style,s
    jsr CheckID
    bcc Open
    jmp FailWithThreeWords

    ;; The ID is valid.
    Open:
    sta Style,s
    tya
    sta Family,s
    sta ChosenFamily
    lda Style,s
    and #$00FF
    sta ChosenStyle
    lda Style,s
    and #$FF00
    xba
    sta ChosenSize
    phb
    phk
    plb
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    stz WideMode
    pha
    ldx #TOOL_GET_MASTER_SCB
    jsl ToolDispatcher
    pla
    and #MODE_640
    beq HasMode
    lda #8
    sta WideMode

    ;; Makes the dialog.
    HasMode:
    jsr LockMembers
    lda MembersPointer
    ldy #AREA_FAMILY_MEMBERS
    sta [Area],y
    lda MembersPointer + 2
    iny
    iny
    sta [Area],y
    jsr OpenDialog
    lda #TASK_MASK
    sta EventRecord + 20
    stz EventRecord + 22

    ;; The caret blinks, and the <TaskMaster> gets the next event.
    NextEvent:
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_IDLE
    jsl ToolDispatcher
    pha
    pea $FFFF
    pea 0
    tdc
    clc
    adc #EventRecord
    pha
    ldx #TOOL_TASK_MASTER
    jsl ToolDispatcher
    pla
    cmp #TASK_KEY
    bne CheckCode
    brl KeyPressed

    ;; Is it a click in a window's contents? The user hears a beep for other places.
    CheckCode:
    cmp #WINDOW_CONTENT
    beq Click
    cmp #FIRST_WINDOW_CODE
    bcc Update
    ldx #TOOL_SYS_BEEP
    jsl ToolDispatcher
    bra Update

    ;; Must the dialog's window be drawn again?
    Update:
    pha
    pha
    pei (DialogWindow + 2)
    pei (DialogWindow)
    ldx #TOOL_GET_UPDATE_RGN
    jsl ToolDispatcher
    plx
    ply
    bne CheckRegion
    cpx #0

    ; The region's handle is 0 only for an error.
    beq NextEvent

    ;; Its update region has a handle: is it empty?
    CheckRegion:
    pha
    phy
    phx
    ldx #TOOL_EMPTY_RGN
    jsl ToolDispatcher
    pla
    bne NextEvent
    pei (DialogWindow + 2)
    pei (DialogWindow)
    ldx #TOOL_BEGIN_UPDATE
    jsl ToolDispatcher
    jsl FIRMWARE_BANK + DrawDialog
    pei (DialogWindow + 2)
    pei (DialogWindow)
    ldx #TOOL_END_UPDATE
    jsl ToolDispatcher
    brl NextEvent

    ;; Which control is the click in?
    Click:
    pha
    pea 0
    tdc
    clc
    adc #ClickedControl
    pha
    pei (EventRecord + 12)
    pei (EventRecord + 10)
    pei (DialogWindow + 2)
    pei (DialogWindow)
    ldx #TOOL_FIND_CONTROL
    jsl ToolDispatcher
    pla
    bne Track
    brl SizeTextClicked

    ;; Follows the button in it.
    Track:
    pha
    pei (EventRecord + 12)
    pei (EventRecord + 10)
    pea $FFFF
    pha
    pei (ClickedControl + 2)
    pei (ClickedControl)
    ldx #TOOL_TRACK_CONTROL
    jsl ToolDispatcher
    pla
    beq ClickEnd

    ; A click in a list counts, and one in a button or a check box, but not one in the parts of a scroll bar.
    cmp #LIST_PART
    beq DoControl
    cmp #SCROLL_BAR_PARTS
    bcc DoControl

    ;; Goes on without doing anything.
    ClickEnd:
    brl NextEvent

    ;; Goes to the action whose number the resource has as the control's reference value. All styles have the same
    ;; one.
    DoControl:
    pha
    pha
    pei (ClickedControl + 2)
    pei (ClickedControl)
    ldx #TOOL_GET_CTL_REF_CON
    jsl ToolDispatcher
    pla
    plx
    bne DoAction
    cmp #PARTS_KNOWN
    bcs DoAction
    asl a
    tax
    lda FIRMWARE_BANK + ControlActions,x

    ;; The actions are places to return to.
    DoAction:
    dec a
    pha
    rts

    ;; There is nothing to do.
    Ignore:
    brl NextEvent
.endproc

;; Where <ChooseFont> goes on for the controls of its dialog, by the numbers in their reference values: none, the
;; families, the sizes, the size to edit, OK, Cancel, no style, a style, and nothing for the others.
ControlActions:
    .word ChooseFont::Ignore
    .word FamilyClicked
    .word SizeClicked
    .word SizeTextClicked
    .word ChooseDone
    .word ChooseCancel
    .word PlainClicked
    .word StyleClicked
    .word ChooseFont::Ignore
    .word ChooseFont::Ignore
    .word ChooseFont::Ignore
    .word ChooseFont::Ignore
    .word ChooseFont::Ignore
    .word ChooseFont::Ignore
    .word ChooseFont::Ignore
    .word ChooseFont::Ignore

;; The user has chosen the font: ends the dialog, or shows the alert if the size isn't valid.
.proc ChooseDone
    jsr ReadSize
    lda ChosenSize
    bne ReadStyles

    ;; The size isn't one from 1 to 255.
    BadSize:
    jsr ShowSizeAlert
    brl ChooseFont::NextEvent

    ;; The size isn't 0. Reads the check boxes, from the last one on, for a bit each.
    ReadStyles:
    cmp #256
    bcs BadSize
    stz ChosenStyle
    ldx #16

    ;; Is the box checked?
    NextBox:
    asl ChosenStyle
    phx
    pha
    lda StyleBoxes + 2,x
    pha
    lda StyleBoxes,x
    pha
    ldx #TOOL_GET_CTL_VALUE
    jsl ToolDispatcher
    pla
    beq HasBit
    inc ChosenStyle

    ;; Goes on with the box before it.
    HasBit:
    plx
    dex
    dex
    dex
    dex
    bpl NextBox

    ;; Closes the dialog.
    CloseDialog:
    pei (DialogWindow + 2)
    pei (DialogWindow)
    ldx #TOOL_CLOSE_WINDOW
    jsl ToolDispatcher
    pei (MembersHandle + 2)
    pei (MembersHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    jsr UnlockNames
    jsr UnlockArea
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    plb

    ; Has the user chosen another font?
    lda Cancelled
    bne StoreResult
    lda ChosenSize
    xba
    ora ChosenStyle
    tay
    cmp ChooseFont::Style,s
    bne Install
    lda ChosenFamily
    cmp ChooseFont::Family,s
    bne Install
    bra StoreResult

    ;; Installs the font, unscaled or scaled.
    Install:
    phy
    pei (ChosenFamily)
    pea 0
    jsl FIRMWARE_BANK + InstallChosen

    ;; Stores the ID that was chosen.
    StoreResult:
    lda ChosenFamily
    sta ChooseFont::Result,s
    lda ChosenSize
    xba
    ora ChosenStyle
    sta ChooseFont::Result + 2,s
    jmp EndWithThreeWords
.endproc

;; Has <InstallFont> install a font, as a call with an address on the stack.
.proc InstallChosen
    tdc
    jsl FIRMWARE_BANK + InstallFont
    rtl
.endproc

;; The user has cancelled: ends the dialog with 0.
.proc ChooseCancel
    stz ChosenFamily
    stz ChosenSize
    stz ChosenStyle
    inc Cancelled
    brl ChooseDone::CloseDialog
.endproc

;; The user has clicked the check box for no style: checks it, and takes the checks of the others away.
.proc PlainClicked
    pea 1
    pei (PlainBox + 2)
    pei (PlainBox)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    ldx #16

    ;; Takes the next one's away.
    NextBox:
    phx
    pea 0
    lda StyleBoxes + 2,x
    pha
    lda StyleBoxes,x
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    plx
    dex
    dex
    dex
    dex
    bpl NextBox
    brl ChooseFont::NextEvent
.endproc

;; The user has clicked the check box of a style: changes it, and takes the check of the one for no style away. It
;; stays away when no style is left.
.proc StyleClicked
    pha
    pei (ClickedControl + 2)
    pei (ClickedControl)
    ldx #TOOL_GET_CTL_VALUE
    jsl ToolDispatcher
    pla
    eor #1
    pha
    pei (ClickedControl + 2)
    pei (ClickedControl)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    pea 0
    pei (PlainBox + 2)
    pei (PlainBox)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher
    brl ChooseFont::NextEvent
.endproc

;; The user has clicked a family: shows its sizes.
.proc FamilyClicked
    jsr ReadSize

    ; Finds the member that is selected.
    pha
    pea 0
    pei (FamilyControl + 2)
    pei (FamilyControl)
    ldx #TOOL_NEXT_MEMBER2
    jsl ToolDispatcher
    pla
    beq Exit
    dec a
    ldy #2
    asl a
    asl a
    asl a
    clc
    adc [MembersHandle]
    sta MembersPointer
    lda [MembersHandle],y
    adc #0
    sta MembersPointer + 2
    ldy #MEMBER_FAMILY
    lda [MembersPointer],y
    sta ChosenFamily
    jsr FillSizes

    ;; Goes on.
    Exit:
    brl ChooseFont::NextEvent
.endproc

;; The user has clicked a size: shows it as the size to edit too.
.proc SizeClicked
    pha

    ; Finds the member that is selected.
    pea 0
    pei (SizeControl + 2)
    pei (SizeControl)
    ldx #TOOL_NEXT_MEMBER2
    jsl ToolDispatcher
    pla
    beq Exit
    dec a
    sta Pointer
    asl a
    asl a
    clc
    adc Pointer
    clc
    adc #AREA_SIZES
    clc
    adc Area
    sta Pointer
    lda Area + 2
    adc #0
    sta Pointer + 2
    lda [Pointer]
    sta ChosenSize
    jsr WriteSize
    jsr SetSizeText
    jsr SelectSizeText
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_UPDATE
    jsl ToolDispatcher

    ;; Goes on.
    Exit:
    brl ChooseFont::NextEvent
.endproc

;; The user has clicked the size to edit, or a place without a control.
.proc SizeTextClicked
    pea 0
    tdc
    clc
    adc #EventRecord
    pha
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_CLICK
    jsl ToolDispatcher
    brl ChooseFont::NextEvent
.endproc

;; The user has pressed a key: Return ends the dialog, and digits and the keys to edit go to the size.
.proc KeyPressed
    lda EventRecord + 2
    and #$00FF
    cmp #KEY_RETURN
    bne CheckKey
    brl ChooseDone

    ;; Is it a key to edit with?
    CheckKey:
    cmp #KEY_LEFT
    beq GiveKey
    cmp #KEY_RIGHT
    beq GiveKey
    cmp #KEY_DELETE
    beq GiveKey
    cmp #KEY_CLEAR
    beq GiveKey
    cmp #KEY_FORWARD
    beq GiveKey
    cmp #KEY_TO_END
    beq GiveKey
    cmp #'0'
    bcc Refuse
    cmp #'9' + 1
    bcs Refuse

    ;; Gives the key to LineEdit.
    GiveKey:
    pha
    pei (EventRecord + 14)
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_KEY
    jsl ToolDispatcher
    brl ChooseFont::NextEvent

    ;; Beeps for another key.
    Refuse:
    ldx #TOOL_SYS_BEEP
    jsl ToolDispatcher
    brl ChooseFont::NextEvent
.endproc

;; Makes the dialog's window from its resource, fills its lists, and checks the boxes for the style to start with.
.proc OpenDialog
    ;; The style's bits that are left.
    StyleLeft = $B8

    pha
    pha
    pea RESOURCE_WINDOW
    ldx WideMode
    lda a:DialogWindows + 2,x
    pha
    lda a:DialogWindows,x
    pha
    ldx #TOOL_GET_ROM_RESOURCE
    jsl ToolDispatcher
    pla
    sta DialogWindow
    pla
    sta DialogWindow + 2
    ldy #HANDLE_ATTRIBUTES
    lda [DialogWindow],y
    ora #ATTRIBUTE_LOCKED
    sta [DialogWindow],y
    ldy #2
    lda [DialogWindow],y
    tax
    lda [DialogWindow]
    sta DialogWindow
    stx DialogWindow + 2

    ; The title, the reference value and the definition procedure are 0, and the window has a routine that draws its
    ; contents.
    ldx #0
    phx
    phx
    phx
    phx
    phx
    phx
    pea FIRMWARE_BANK >> 16
    pea DrawDialog
    phx
    phx
    phx
    lda DialogWindow + 2
    pha
    lda DialogWindow
    pha
    pea RESOURCE_WINDOW
    ldx #TOOL_NEW_WINDOW2
    jsl ToolDispatcher
    pla
    sta DialogWindow
    pla
    sta DialogWindow + 2
    pea RESOURCE_WINDOW
    ldx WideMode
    lda a:DialogWindows + 2,x
    pha
    lda a:DialogWindows,x
    pha
    ldx #TOOL_RELEASE_ROM_RESOURCE
    jsl ToolDispatcher
    pei (DialogWindow + 2)
    pei (DialogWindow)
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pha
    pha
    lda DialogWindow + 2
    pha
    lda DialogWindow
    pha
    pea 0
    pea CONTROL_FAMILIES
    ldx #TOOL_GET_CTL_HANDLE_FROM_ID
    jsl ToolDispatcher
    pla
    sta FamilyControl
    pla
    sta FamilyControl + 2
    ldx #0
    phx
    phx
    pea 1
    lda MembersHandle + 2
    pha
    lda MembersHandle
    pha
    pea 1
    ldy #AREA_FAMILY_COUNT
    lda [Area],y
    pha
    lda FamilyControl + 2
    pha
    lda FamilyControl
    pha
    ldx #TOOL_NEW_LIST2
    jsl ToolDispatcher
    ldy #AREA_FAMILY_COUNT
    lda [Area],y
    sta Left

    ;; Is it the family to start with?
    FindFamily:
    ldy #MEMBER_FAMILY
    lda [MembersPointer],y
    cmp ChosenFamily
    beq SelectFamily
    jsr NextMember
    dec Left
    bne FindFamily
    bra MakeSizes

    ;; Selects it.
    SelectFamily:
    ldy #AREA_FAMILY_COUNT
    lda [Area],y
    sec
    sbc Left
    inc a
    pha
    lda FamilyControl + 2
    pha
    lda FamilyControl
    pha
    ldx #TOOL_SELECT_MEMBER2
    jsl ToolDispatcher

    ;; Fills the list of the sizes.
    MakeSizes:
    pha
    pha
    lda DialogWindow + 2
    pha
    lda DialogWindow
    pha
    pea 0
    pea CONTROL_SIZES
    ldx #TOOL_GET_CTL_HANDLE_FROM_ID
    jsl ToolDispatcher
    pla
    sta SizeControl
    pla
    sta SizeControl + 2

    ; The count is 1, but <FillSizes> stores 0 before anything reads it.
    lda #1
    ldy #AREA_SIZE_COUNT
    sta [Area],y
    jsr FillSizes
    pha
    pha
    lda DialogWindow + 2
    pha
    lda DialogWindow
    pha
    pea 0
    pea CONTROL_SIZE_TEXT
    ldx #TOOL_GET_CTL_HANDLE_FROM_ID
    jsl ToolDispatcher
    pla
    sta SizeEditor
    pla
    sta SizeEditor + 2
    ldx #CONTROL_PLAIN
    stz BoxOffset

    ;; Stores the handle of the next check box.
    NextBox:
    phx
    pha
    pha
    lda DialogWindow + 2
    pha
    lda DialogWindow
    pha
    pea 0
    phx
    ldx #TOOL_GET_CTL_HANDLE_FROM_ID
    jsl ToolDispatcher
    ldx BoxOffset
    pla
    sta PlainBox,x
    pla
    sta PlainBox + 2,x
    lda BoxOffset
    clc
    adc #4
    sta BoxOffset
    plx
    inx
    cpx #CONTROL_LAST + 1
    bcc NextBox
    lda ChosenSize
    jsr WriteSize
    jsr SetSizeText
    jsr SelectSizeText
    lda ChosenStyle
    beq CheckPlain
    sta StyleLeft
    lda #5
    sta Left
    ldx #0

    ;; Checks the box of the next style, if the style has it.
    CheckStyle:
    phx
    lsr StyleLeft
    bcc NextStyle
    pea 1
    lda StyleBoxes + 2,x
    pha
    lda StyleBoxes,x
    pha
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Goes on with the next one.
    NextStyle:
    plx
    inx
    inx
    inx
    inx
    dec Left
    bne CheckStyle
    brl Show

    ;; Checks the one for no style.
    CheckPlain:
    pea 1
    pei (PlainBox + 2)
    pei (PlainBox)
    ldx #TOOL_SET_CTL_VALUE
    jsl ToolDispatcher

    ;; Shows the window.
    Show:
    pei (DialogWindow + 2)
    pei (DialogWindow)
    ldx #TOOL_SHOW_WINDOW
    jsl ToolDispatcher
    rts
.endproc

;; Fills the list of sizes with those of the real fonts of the chosen family, sorts it, and selects the chosen size.
.proc FillSizes
    ;; The fonts that were looked at, and then the sizes to look at.
    Left = $DA

    jsr LockFonts
    lda #0
    ldy #AREA_SIZE_COUNT
    sta [Area],y
    sta Left
    lda Area
    clc
    adc #AREA_SIZES
    sta Pointer
    lda Area + 2
    adc #0
    sta Pointer + 2
    ldx #0

    ;; Is it a real font of the family?
    CheckFont:
    lda [Fonts]
    cmp ChosenFamily
    bne SkipFont
    ldy #FONT_ENTRY_STATUS
    lda [Fonts],y
    and #STATUS_UNREAL
    bne SkipFont
    ldy #FONT_ENTRY_STYLE
    lda [Fonts],y
    and #$FF00
    xba
    txy
    sta [Pointer],y
    inx
    inx
    inx
    inx
    inx
    ldy #AREA_SIZE_COUNT
    lda [Area],y
    inc a
    sta [Area],y
    cmp #MOST_SIZES
    beq MakeList

    ;; Goes on with the next font.
    SkipFont:
    jsr NextFont
    inc Left
    lda Left
    cmp FontCount
    bne CheckFont

    ;; Has the control take the list.
    MakeList:
    jsr UnlockFonts
    ldx #0
    pea FIRMWARE_BANK >> 16
    pea SizeMemberText
    pea 1
    lda Area
    clc
    adc #AREA_SIZES
    tay
    lda Area + 2
    adc #0
    pha
    phy
    phx
    ldy #AREA_SIZE_COUNT
    lda [Area],y
    pha
    lda SizeControl + 2
    pha
    lda SizeControl
    pha
    ldx #TOOL_NEW_LIST2
    jsl ToolDispatcher
    pea FIRMWARE_BANK >> 16
    pea CompareSizes
    lda SizeControl + 2
    pha
    lda SizeControl
    pha
    ldx #TOOL_SORT_LIST2
    jsl ToolDispatcher
    ldy #AREA_SIZE_COUNT
    lda [Area],y
    beq Select
    sta Left
    ldy #0

    ;; Is it the chosen size?
    FindSize:
    lda [Pointer],y
    cmp ChosenSize
    beq Found
    iny
    iny
    iny
    iny
    iny
    dec Left
    bne FindSize
    bra Select

    ;; It is: selects the member. For another size, the last size goes in as the member's number, a bug of Apple's,
    ;; which can change a byte after the list.
    Found:
    ldy #AREA_SIZE_COUNT
    lda [Area],y
    sec
    sbc Left
    inc a

    ;; Selects the member in A.
    Select:
    pha
    lda SizeControl + 2
    pha
    lda SizeControl
    pha
    ldx #TOOL_SELECT_MEMBER2
    jsl ToolDispatcher
    rts
.endproc

;; Takes the chosen size from the text that the user has edited.
.proc ReadSize
    pha
    pha
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_GET_TEXT_HAND
    jsl ToolDispatcher
    pla
    sta Work
    pla
    sta Work + 2
    pha
    ldy #2
    lda [Work],y
    pha
    lda [Work]
    pha
    pha
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_GET_TEXT_LEN
    jsl ToolDispatcher
    pea 0
    ldx #TOOL_DEC2_INT
    jsl ToolDispatcher
    pla
    sta ChosenSize
    rts
.endproc

;; Has the size to edit be the one of <WriteSize>.
.proc SetSizeText
    lda Area
    clc
    adc #AREA_SIZE_DIGITS
    tax
    lda Area + 2
    adc #0
    pha
    phx
    ldy #AREA_SIZE_TEXT
    lda [Area],y
    and #$00FF
    pha
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_SET_TEXT
    jsl ToolDispatcher
    rts
.endproc

;; Selects all of the size to edit.
.proc SelectSizeText
    pea 0
    pea 3
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_SET_SELECT
    jsl ToolDispatcher
    rts
.endproc

;; Selects the size to edit, and shows the alert for one that isn't valid.
.proc ShowSizeAlert
    jsr SelectSizeText
    lda Area
    clc
    adc #AREA_ALERT
    sta Pointer
    lda Area + 2
    adc #0
    sta Pointer + 2
    ldx WideMode
    ldy #0

    ;; Copies a word of the alert's rectangle.
    CopyRectangle:
    lda a:AlertRectangles,x
    sta [Pointer],y
    inx
    inx
    iny
    iny
    cpy #8
    bne CopyRectangle
    pha
    lda Pointer + 2
    pha
    lda Pointer
    pha
    pea 0
    pea 0
    ldx #TOOL_STOP_ALERT
    jsl ToolDispatcher
    pla
    rts
.endproc

;; Makes the members of the list of families, and sorts them. The names stay locked.
;; Out: carry = set for an error in X
.proc MakeMembers
    ;; <CHOOSE_BASE> for base families only, in a call that has pushed its direct page.
    Choose = $0B

    ;; The families to do.
    FamiliesLeft = $A0

    ;; The same as <Choose>.
    ChooseBits = $A4

    lda Choose,s
    sta ChooseBits
    pha
    pha
    jsl FIRMWARE_BANK + CountForMembers
    pla
    sta FamiliesLeft
    asl a
    asl a
    asl a
    jsr MakeBlock
    bcc HasBlock
    rts

    ;; The block for them is there.
    HasBlock:
    sta MembersHandle
    stx MembersHandle + 2
    lda FamiliesLeft
    ldy #AREA_FAMILY_COUNT
    sta [Area],y
    jsr LockNames
    jsr LockFamilies
    jsr LockMembers
    lda MembersPointer
    ldy #AREA_FAMILY_MEMBERS
    sta [Area],y
    lda MembersPointer + 2
    iny
    iny
    sta [Area],y

    ;; Is the family to be in the list?
    CheckFamily:
    ldy #FAMILY_STATUS
    lda ChooseBits
    beq AddMember
    lda [Families],y
    and #STATUS_NOT_ON_DISK
    bne SkipFamily

    ;; Adds a member for it.
    AddMember:
    lda #0
    sta [MembersPointer],y
    dey
    dey
    clc
    lda NamesPointer
    adc [Families],y
    sta [MembersPointer]
    lda NamesPointer + 2
    adc #0
    sta [MembersPointer],y
    lda [Families]
    ldy #MEMBER_FAMILY
    sta [MembersPointer],y
    jsr NextMember
    dec FamiliesLeft
    beq Sort

    ;; Goes on with the next one.
    SkipFamily:
    jsr NextFamily
    bra CheckFamily

    ;; Sorts the members by their names.
    Sort:
    pea 0
    pea 0
    ldx Area + 2
    lda Area
    clc
    adc #AREA_FAMILY_LIST
    bcc HasPointer
    inx

    ;; The pointer to the list record is right.
    HasPointer:
    phx
    pha
    ldx #TOOL_SORT_LIST
    jsl ToolDispatcher
    jsr UnlockFamilies
    jsr UnlockMembers
    clc
    rts
.endproc

;; Has <CountFamilies> count the families, as a call with an address on the stack.
.proc CountForMembers
    tdc
    jsl FIRMWARE_BANK + CountFamilies
    rtl
.endproc

;; Draws the contents of the dialog's window, for the <TaskMaster>.
.proc DrawDialog
    phb
    phk
    plb
    phd
    pha
    pha
    pea 0
    pea FONT_TOOL_SET
    ldx #TOOL_GET_WAP
    jsl ToolDispatcher
    pld
    pla
    lda [AreaHandle]
    sta Area
    ldy #2
    lda [AreaHandle],y
    sta Area + 2
    lda DialogWindow + 2
    pha
    lda DialogWindow
    pha
    ldx #TOOL_DRAW_CONTROLS
    jsl ToolDispatcher
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_UPDATE
    jsl ToolDispatcher
    pha
    pha
    pei (SizeEditor + 2)
    pei (SizeEditor)
    ldx #TOOL_GET_CTL_TITLE
    jsl ToolDispatcher
    ldx #TOOL_LE_ACTIVATE
    jsl ToolDispatcher
    pld
    plb
    rtl
.endproc

;; Gives the text of a member of the list of sizes, for the List Manager.
.proc SizeMemberText
    jsl FIRMWARE_BANK + MakeMemberText
    rtl
.endproc

;; Writes the size of a member as text, and puts the pointer to it in the caller's result.
.proc MakeMemberText
    ;; The pointer to the member.
    MemberPointer = $0D

    ;; The pointer to the text.
    Result = $15

    phd
    pha
    pha
    pea 0
    pea FONT_TOOL_SET
    ldx #TOOL_GET_WAP
    jsl ToolDispatcher
    pld
    pla
    lda [AreaHandle]
    sta Area
    ldy #2
    lda [AreaHandle],y
    sta Area + 2
    lda MemberPointer,s
    sta Pointer
    lda MemberPointer + 2,s
    sta Pointer + 2
    lda [Pointer]
    jsr WriteSize
    lda Area
    clc
    adc #AREA_SIZE_TEXT
    sta Result,s
    lda Area + 2
    adc #0
    sta Result + 2,s
    ldy #12
    jml EndCallWithoutError
.endproc

;; Compares two members of the list of sizes, for the List Manager.
.proc CompareSizes
    jsl FIRMWARE_BANK + CompareMembers
    rtl
.endproc

;; Compares the sizes of two members.
;; Out: carry = set if the second is as large as the first, or larger
.proc CompareMembers
    ;; The pointer to a member.
    Second = $09

    ;; The pointer to the other member, which was pushed first.
    First = $0D

    phd
    tsc
    tcd
    lda [Second]
    cmp [First]
    bcs NotSmaller
    ldy #8
    jml EndCallWithoutError

    ;; The second isn't smaller.
    NotSmaller:
    ldy #8
    jml EndCallWithPage
.endproc

;; Writes a size as text to the work area.
;; In: A = the size
.proc WriteSize
    pha
    lda Area
    clc
    adc #AREA_SIZE_DIGITS
    tax
    lda Area + 2
    adc #0
    pha
    sta Pointer + 2
    phx
    stx Pointer
    pea 3
    pea 0
    ldx #TOOL_INT2_DEC
    jsl ToolDispatcher
    ldx #3

    ;; Moves the digits over a space at the start.
    SkipSpace:
    lda [Pointer]
    and #$00FF
    cmp #$0020
    bne StoreLength
    ldy #1
    lda [Pointer],y
    dey
    sta [Pointer],y
    dex
    bra SkipSpace

    ;; Stores the length, with the first digit.
    StoreLength:
    stx DigitCount
    lda [Pointer]
    and #$00FF
    xba
    ora DigitCount
    ldy #AREA_SIZE_TEXT
    sta [Area],y
    rts
.endproc
