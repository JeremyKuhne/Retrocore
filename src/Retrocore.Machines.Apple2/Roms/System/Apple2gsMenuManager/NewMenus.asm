; retrocore: style=strict
;; The calls that make menus and menu bars, from a text or from templates.

;; NewMenu2: makes a menu from a template.
.proc NewMenu2
    ;; The kind of the reference to the template: 0 for a pointer, 1 for a handle, 2 for a resource.
    Kind = $0E

    ;; The handle of the template, or 0.
    TemplateHandle = $EE

    ;; The number of its resource, or 0.
    ResourceNumber = $F6

    jsr BeginMenuCall
    stz TemplateHandle
    stz TemplateHandle + 2
    stz ResourceNumber
    stz ResourceNumber + 2
    lda Kind,s
    asl a
    tax
    jmp (MenuTemplateKinds,x)
.endproc

;; Where <CreateMenu> starts for each kind of reference.
MenuTemplateKinds:
    .word CreateMenu::FromPointer
    .word CreateMenu::FromHandle
    .word CreateMenu::FromResource

;; Makes the menu for <NewMenu2>, and ends the call.
;; Out: A = 0, carry = clear
.proc CreateMenu
    ;; The reference to the template.
    Reference = $0A

    ;; The menu's handle, for the caller.
    Result = $10

    ;; The handle of the template, or 0.
    TemplateHandle = $EE

    ;; The pointer to it.
    TemplatePointer = $F2

    ;; The number of its resource, or 0.
    ResourceNumber = $F6

    ;; The number of items, and later the place in the menu for the next one.
    ItemCount = $FA

    ;; The place in the template of the next item's reference.
    TemplatePlace = $FC

    ;; The bytes of the menu's record.
    RecordSize = $FE

    ;; The template is a resource.
    FromResource:
    lda Reference,s
    sta ResourceNumber
    lda Reference + 2,s
    sta ResourceNumber + 2
    pha
    pha
    pea RESOURCE_MENU
    lda Reference + 8,s
    pha
    lda Reference + 8,s
    pha
    ldx #TOOL_CM_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    plx
    sta Reference,s
    txa
    sta Reference + 2,s

    ;; The reference is a handle: locks the block.
    FromHandle:
    lda Reference + 2,s
    sta TemplateHandle + 2
    lda Reference,s
    sta TemplateHandle
    ldy #HANDLE_ATTRIBUTES
    lda [TemplateHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [TemplateHandle],y
    dey
    dey
    lda [TemplateHandle],y
    sta Reference + 2,s
    lda [TemplateHandle]
    sta Reference,s

    ;; The reference is a pointer.
    FromPointer:
    lda Reference + 2,s
    sta TemplatePointer + 2
    lda Reference,s
    sta TemplatePointer
    stz ItemCount
    stz RecordSize
    ldy #MENU_TEMPLATE_ITEMS
    lda #MENU_RECORD_SIZE

    ;; Is there another item?
    CountItem:
    clc
    adc RecordSize
    sta RecordSize
    lda [TemplatePointer],y
    iny
    iny
    ora [TemplatePointer],y
    beq MakeRecord
    inc ItemCount
    lda #ITEM_RECORD_SIZE
    iny
    iny
    bra CountItem

    ;; Makes the block for the menu's record.
    MakeRecord:
    lda RecordSize
    jsr NewMenuBlock
    sta MenuHandle
    sta Result,s
    stx MenuHandle + 2
    txa
    sta Result + 2,s
    bcc HasRecord
    brl Exit

    ;; The block is there.
    HasRecord:
    jsr LockMenu
    jsr LoadMenuPointer
    lda #0
    ldy RecordSize
    bra CheckWord

    ;; Clears a word of it.
    ClearWord:
    sta [MenuPointer],y

    ;; Is there another?
    CheckWord:
    dey
    dey
    bpl ClearWord
    ldy #MENU_TEMPLATE_ID
    lda [TemplatePointer],y
    ldy #MENU_ID
    sta [MenuPointer],y
    ldy #MENU_TEMPLATE_FLAGS
    lda [TemplatePointer],y
    and #$FFFF - ITEM_KIND_MASK
    ldy #MENU_FLAGS
    sta [MenuPointer],y
    ldy #MENU_ITEM_COUNT
    lda ItemCount
    sta [MenuPointer],y
    ldy #MENU_TEMPLATE_TITLE
    lda [TemplatePointer],y
    ldy #MENU_TITLE
    sta [MenuPointer],y
    ldy #MENU_TEMPLATE_TITLE + 2
    lda [TemplatePointer],y
    ldy #MENU_TITLE + 2
    sta [MenuPointer],y
    jsr LoadMenuTitle
    sta WorkPointer
    stx WorkPointer + 2
    lda [WorkPointer]
    cmp #TITLE_LOGO
    bne AddItems
    ldy #MENU_TITLE_WIDTH
    lda #LOGO_TITLE_WIDTH
    sta [MenuPointer],y

    ;; Copies the items.
    AddItems:
    lda #MENU_ITEMS
    sta ItemCount
    lda #MENU_TEMPLATE_ITEMS
    sta TemplatePlace
    ldy #MENU_TEMPLATE_FLAGS
    lda [TemplatePointer],y
    and #ITEM_KIND_MASK
    xba
    lsr a
    lsr a
    lsr a
    lsr a
    sta WorkFlag

    ;; Copies the next one.
    AnotherItem:
    ldy TemplatePlace
    lda [TemplatePointer],y
    sta SourcePointer
    iny
    iny
    ora [TemplatePointer],y
    beq ReleaseTemplate
    lda [TemplatePointer],y
    sta SourcePointer + 2
    lda WorkFlag
    ldy ItemCount
    jsr CopyItem
    lda ItemCount
    clc
    adc #ITEM_RECORD_SIZE
    sta ItemCount
    lda TemplatePlace
    clc
    adc #4
    sta TemplatePlace
    bra AnotherItem

    ;; Unlocks the template, and releases its resource.
    ReleaseTemplate:
    jsr UnlockMenu
    lda TemplateHandle + 1
    beq Exit
    ldy #HANDLE_ATTRIBUTES
    lda [TemplateHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [TemplateHandle],y
    lda ResourceNumber
    bne IsResource
    lda ResourceNumber + 2
    beq Exit

    ;; It is one.
    IsResource:
    pea RESOURCE_MENU
    lda ResourceNumber + 2
    pha
    lda ResourceNumber
    pha
    ldx #TOOL_CM_RELEASE_RESOURCE
    jsl ToolDispatcher

    ;; Ends the call.
    Exit:
    brl EndWithThreeWords
.endproc

;; Copies the template of an item to a menu's record.
;; In: A = the kind of the reference in <SourcePointer>, Y = the item's place in the record
.proc CopyItem
    sty WorkItem
    asl a
    tax
    jmp (ItemTemplateKinds,x)
.endproc

;; Where <TakeItemTemplate> starts for each kind of reference.
ItemTemplateKinds:
    .word TakeItemTemplate::FromPointer
    .word TakeItemTemplate::FromHandle
    .word TakeItemTemplate::FromResource

;; Copies the 12 bytes of the item from the template at <SourcePointer> to the menu's record at the place <WorkItem>.
.proc TakeItemTemplate
    ;; The template is a resource.
    FromResource:
    ldy #RESOURCE_MENU_ITEM
    lda SourcePointer
    ldx SourcePointer + 2
    jsr LoadAndRelease
    sta SourcePointer
    stx SourcePointer + 2

    ;; The reference is a handle.
    FromHandle:
    ldy #HANDLE_BLOCK + 2
    lda [SourcePointer],y
    tax
    lda [SourcePointer]
    sta SourcePointer
    stx SourcePointer + 2

    ;; The reference is a pointer.
    FromPointer:
    ldy #ITEM_TEMPLATE_ID
    ldx WorkItem

    ;; Copies the next word.
    NextWord:
    lda [SourcePointer],y
    iny
    iny
    phy
    txy
    sta [MenuPointer],y
    iny
    iny
    tyx
    ply
    cpy #ITEM_TEMPLATE_ID + ITEM_RECORD_SIZE
    beq Exit
    brl NextWord

    ;; Returns.
    Exit:
    rts
.endproc

;; The call $440F, which the *Toolbox Reference* doesn't have: gives the pointer to the title of the menu whose handle
;; the caller gives.
;; Out: A = 0, carry = clear
.proc GetTitleOfMenu
    ;; The menu's handle.
    Subject = $0A

    ;; The pointer to the title.
    Result = $0E

    jsr BeginMenuCall
    lda Subject,s
    sta MenuHandle
    lda Subject + 2,s
    sta MenuHandle + 2
    jsr LockMenu
    jsr LoadMenuPointer
    jsr LoadMenuTitle
    sta Result,s
    txa
    sta Result + 2,s
    jsr UnlockMenu
    brl EndWithLong
.endproc

;; Gives the pointer to the item's title.
;; Out: A = the low word of the pointer, X = its high word
.proc LoadItemTitle
    ldy #ITEM_TITLE
    lda [ItemPointer],y
    sta StringPointer
    iny
    iny
    lda [ItemPointer],y
    sta StringPointer + 2
    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    and #TITLE_KIND_MASK
    bne CheckHandle
    brl LoadMenuTitle::FromPointer

    ;; The reference isn't a pointer.
    CheckHandle:
    cmp #TITLE_KIND_HANDLE
    bne IsResource
    brl LoadMenuTitle::FromHandle

    ;; It is a resource's number.
    IsResource:
    brl LoadMenuTitle::FromResource
.endproc

;; Gives the pointer to the menu's title.
;; Out: A = the low word of the pointer, X = its high word
.proc LoadMenuTitle
    ldy #MENU_TITLE
    lda [MenuPointer],y
    sta StringPointer
    iny
    iny
    lda [MenuPointer],y
    sta StringPointer + 2
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #TITLE_KIND_MASK
    beq FromPointer
    cmp #TITLE_KIND_HANDLE
    beq FromHandle

    ;; The title is a resource.
    FromResource:
    ldy #RESOURCE_PASCAL_STRING
    lda StringPointer
    ldx StringPointer + 2
    jsr LoadAndRelease
    sta StringPointer
    stx StringPointer + 2

    ;; <StringPointer> has a handle.
    FromHandle:
    ldy #2
    lda [StringPointer],y
    tax
    lda [StringPointer]
    sta StringPointer
    stx StringPointer + 2

    ;; It has the pointer.
    FromPointer:
    lda StringPointer
    ldx StringPointer + 2
    rts
.endproc

;; Loads a resource, and releases it at once, so that its block stays only as long as the Memory Manager doesn't need
;; the place.
;; In: A = the low word of its number, X = the high word, Y = its type
;; Out: A = the low word of its handle, X = the high word
.proc LoadAndRelease
    phy
    phx
    pha
    pha
    pha
    phy
    phx
    pha
    ldx #TOOL_CM_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta WorkPointer
    pla
    sta WorkPointer + 2
    ldx #TOOL_CM_RELEASE_RESOURCE
    jsl ToolDispatcher
    lda WorkPointer
    ldx WorkPointer + 2
    rts
.endproc

;; NewMenu: makes a menu from a text, whose lines are the title and the items.
;;
;; <ParseMenu> reads the text twice: for the size of the record, and to fill it.
;; Out: A = 0, carry = clear
.proc NewMenu
    ;; The menu's handle.
    Result = $0E

    ;; The bytes of the menu's record.
    RecordSize = $EA

    jsr BeginMenuCall
    ldx #0
    jsr ParseMenu
    lda RecordSize
    jsr NewMenuBlock
    sta MenuHandle
    stx MenuHandle + 2
    bcs Exit
    jsr LockMenu
    jsr LoadMenuPointer
    lda #0
    ldy RecordSize
    bra CheckWord

    ;; Clears a word of the record.
    ClearWord:
    sta [MenuPointer],y

    ;; Is there another?
    CheckWord:
    dey
    dey
    bpl ClearWord
    ldx #1
    jsr ParseMenu

    ;; Ends the call.
    Exit:
    lda MenuHandle
    sta Result,s
    lda MenuHandle + 2
    sta Result + 2,s
    jsr UnlockMenu
    brl EndWithLong
.endproc

;; Reads the text of <NewMenu>, whose lines end with a carriage return or a 0. The first byte of a line tells an item
;; from the line that ends the menu.
;; In: X = 0 for the size of the record, and 1 to fill it
.proc ParseMenu
    ;; The pointer to the text, as the call <NewMenu> has it.
    Text = $0C

    ;; The bytes of the menu's record.
    RecordSize = $EA

    ;; The pointer to the text again, which nothing uses.
    TextStart = $EC

    ;; The first character of the title's line, which nothing uses.
    TitleSign = $F0

    ;; The first character of the first item's line. A line that starts with another ends the menu.
    ItemSign = $F2

    ;; The flags of the line.
    Flags = $F8

    ;; The bytes of the line.
    LineLength = $FC

    lda Text,s
    sta TextStart
    sta TextPointer
    lda Text + 2,s
    sta TextStart + 2
    sta TextPointer + 2
    lda [TextPointer]
    and #$00FF
    sta TitleSign
    stz RecordSize
    stz ItemSign
    jsr ParseLine
    txa
    beq CountMenu

    ; The title's length is where the line's second character was.
    ldy #MENU_TITLE
    lda TextPointer
    sta [MenuPointer],y
    lda TextPointer + 1
    iny
    sta [MenuPointer],y
    lda [TextPointer]
    cmp #TITLE_LOGO_READY
    beq IsLogo
    cmp #TITLE_LOGO
    bne StoreMenu
    lda #TITLE_LOGO_READY
    sta [TextPointer]

    ;; The title is the apple.
    IsLogo:
    ldy #MENU_TITLE_WIDTH
    lda #LOGO_TITLE_WIDTH
    sta [MenuPointer],y

    ;; Stores the flags and the ID.
    StoreMenu:
    ldy #MENU_FLAGS
    lda Flags
    and #MENU_FLAG_DISABLED + MENU_FLAG_XOR
    ora #MENU_FLAG_CACHED
    sta [MenuPointer],y
    lda WorkItem
    sta [MenuPointer]
    ldy MenuPointer + 2
    lda MenuPointer
    clc
    adc #MENU_ITEMS
    bcc HasPlace
    iny

    ;; A and Y have the place of the first item.
    HasPlace:
    sta ItemPointer
    sty ItemPointer + 2

    ;; The size of a record without items.
    CountMenu:
    lda #MENU_RECORD_SIZE
    bra NextLine

    ;; Reads the line of an item.
    AnotherItem:
    jsr AddParsedItem
    lda #ITEM_RECORD_SIZE

    ;; Goes to the next line.
    NextLine:
    clc
    adc RecordSize
    sta RecordSize
    lda TextPointer
    clc
    adc LineLength
    bcc CheckLine
    inc TextPointer + 2

    ;; Is it another item's?
    CheckLine:
    sta TextPointer
    lda [TextPointer]
    and #$00FF
    beq Exit
    cmp #KEY_RETURN
    beq Exit
    ldy ItemSign
    bne CheckSign
    sta ItemSign

    ;; Does it start like the first?
    CheckSign:
    cmp ItemSign
    beq AnotherItem

    ;; Returns.
    Exit:
    rts
.endproc

;; Reads a line of the text of <NewMenu>: the title of a menu or an item, and what follows a backslash.
;;
;; The characters behind the backslash are * with the key's two characters, C with the mark, N with a decimal ID, H
;; with an ID of two bytes, D for disabled, X for the exchange of colors (which is on already, and goes off), V for
;; the line below, and B, I, U, O and S for the styles.
;; In: X = 0 to only read the line, and else to store the title's length in place of the line's second character
;; Out: TextPointer = the title's length and characters
.proc ParseLine
    ;; X at the entry.
    Stores = $01

    ;; The character of the mark.
    Mark = $F4

    ;; The key's two characters.
    Keys = $F6

    ;; The flags.
    Flags = $F8

    ;; The length of the title.
    TitleLength = $FA

    ;; The bytes of the line.
    LineLength = $FC

    phx
    ldy #2

    ;; Looks for the end of the title.
    NextCharacter:
    iny
    lda [TextPointer],y
    and #$00FF
    beq TitleEnds
    cmp #KEY_RETURN
    beq TitleEnds
    cmp #'\'
    bne NextCharacter

    ;; Y has the end.
    TitleEnds:
    dey
    lda Stores,s
    beq ReadOptions
    tyx
    dey
    sty TitleLength
    ldy #1
    lda [TextPointer],y
    and #$FF00
    ora TitleLength
    sta [TextPointer],y
    txy

    ;; Reads what is behind the backslash.
    ReadOptions:
    stz Mark
    stz Keys
    lda #ITEM_FLAG_XOR
    sta Flags
    iny
    lda [TextPointer],y
    and #$00FF
    tax
    brl CheckEnd

    ;; The next character.
    NextOption:
    iny

    ;; Which one is it?
    ReadOption:
    lda [TextPointer],y
    and #$00FF
    cmp #'*'
    bne CheckMark
    iny
    lda [TextPointer],y
    iny
    sta Keys
    and #$FF00
    cmp #$2000
    bne NextOption
    lda Keys
    and #$00FF
    sta Keys
    bra NextOption

    ;; A mark.
    CheckMark:
    cmp #'C'
    bne CheckNumber
    iny
    lda [TextPointer],y
    and #$00FF
    sta Mark
    bra NextOption

    ;; A decimal ID.
    CheckNumber:
    cmp #'N'
    bne CheckBinary
    pha
    pha
    iny
    tya
    ldx TextPointer + 2
    clc
    adc TextPointer
    bcc HasStart
    inx

    ;; The stack has the pointer to the digits.
    HasStart:
    phx
    pha
    ldx #0

    ;; Counts the digits.
    NextDigit:
    lda [TextPointer],y
    and #$00FF
    cmp #'0'
    bcc NumberEnds
    cmp #$3A
    bcs NumberEnds
    iny
    inx
    bra NextDigit

    ;; X has their count.
    NumberEnds:
    phx
    pea 0
    tya
    sta 11,s
    ldx #TOOL_DEC2_INT
    jsl ToolDispatcher
    pla
    sta WorkItem
    ply
    bra ReadOption

    ;; An ID of two bytes.
    CheckBinary:
    cmp #'H'
    bne CheckStyles
    iny
    lda [TextPointer],y
    sta WorkItem
    iny
    bra NextOption

    ;; The other characters change the flags.
    CheckStyles:
    tax
    lda Flags
    cpx #'S'
    bne CheckOutline
    ora #ITEM_FLAG_SHADOW
    bra StoreFlags

    ;; Outlined.
    CheckOutline:
    cpx #'O'
    bne CheckBold
    ora #ITEM_FLAG_OUTLINE
    bra StoreFlags

    ;; Bold.
    CheckBold:
    cpx #'B'
    bne CheckItalic
    ora #ITEM_FLAG_BOLD
    bra StoreFlags

    ;; Italic.
    CheckItalic:
    cpx #'I'
    bne CheckUnderline
    ora #ITEM_FLAG_ITALIC
    bra StoreFlags

    ;; Underlined.
    CheckUnderline:
    cpx #'U'
    bne CheckDivider
    ora #ITEM_FLAG_UNDERLINE
    bra StoreFlags

    ;; With a line below.
    CheckDivider:
    cpx #'V'
    bne CheckDisabled
    ora #ITEM_FLAG_DIVIDER
    bra StoreFlags

    ;; Disabled.
    CheckDisabled:
    cpx #'D'
    bne CheckExchange
    ora #ITEM_FLAG_DISABLED
    bra StoreFlags

    ;; Highlighted another way.
    CheckExchange:
    cpx #'X'
    bne CheckEnd
    eor #ITEM_FLAG_XOR

    ;; Stores the flags.
    StoreFlags:
    sta Flags

    ;; Reads on.
    GoOn:
    brl NextOption

    ;; Does the line end?
    CheckEnd:
    txa
    beq LineEnds
    cpx #KEY_RETURN
    bne GoOn

    ;; Has <TextPointer> be at the title's length.
    LineEnds:
    sty LineLength
    inc TextPointer
    bne Exit
    inc TextPointer

    ;; Returns.
    Exit:
    plx
    rts
.endproc

;; Reads the line of an item with <ParseLine>, and if it is to be stored adds the item at the end of the menu.
;; In: X = 0 to only read the line
.proc AddParsedItem
    jsr ParseLine
    txy
    beq Exit
    lda WorkItem
    sta [ItemPointer]
    ldy #ITEM_TITLE
    lda TextPointer
    sta [ItemPointer],y
    lda TextPointer + 2
    iny
    iny
    sta [ItemPointer],y
    ldy #ITEM_KEYS
    lda ParseLine::Keys
    sta [ItemPointer],y
    iny
    iny
    lda ParseLine::Mark
    sta [ItemPointer],y
    iny
    iny
    lda ParseLine::Flags
    sta [ItemPointer],y
    jsr NextItem
    ldy #MENU_ITEM_COUNT
    lda [MenuPointer],y
    inc a
    sta [MenuPointer],y

    ;; Returns.
    Exit:
    rts
.endproc

;; DisposeMenu: frees a menu's block, but not its cache.
;; Out: A = 0 or the Memory Manager's error, carry = set with one
.proc DisposeMenu
    ;; The menu's handle: its high word, and after a push its low word.
    Subject = $0C

    jsr BeginMenuCall
    lda Subject,s
    pha
    lda Subject,s
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    tay
    brl EndWithLongAndError
.endproc

;; NewMenuBar2: makes a menu bar and its menus from a template.
;;
;; The call has its variables on the stack, which is the direct page.
.proc NewMenuBar2
    phd
    phb
    phk
    plb
    tsc
    sec
    sbc #CreateBar::FRAME_SIZE
    tcs
    tcd
    stz CreateBar::TemplateHandle
    stz CreateBar::TemplateHandle + 2
    stz CreateBar::ResourceNumber
    stz CreateBar::ResourceNumber + 2
    stz CreateBar::MenuBytes
    pha
    pha
    lda CreateBar::Owner + 2
    pha
    lda CreateBar::Owner
    pha
    ldx #TOOL_NEW_MENU_BAR
    jsl ToolDispatcher
    pla
    sta CreateBar::Result
    pla
    sta CreateBar::Result + 2
    lda CreateBar::Kind
    asl a
    tax
    jmp (BarTemplateKinds,x)
.endproc

;; Where <CreateBar> starts for each kind of reference.
BarTemplateKinds:
    .word CreateBar::FromPointer
    .word CreateBar::FromHandle
    .word CreateBar::FromResource

;; Makes the menu bar for <NewMenuBar2>, and ends the call.
;;
;; Both halves of the resource's number are stored in the low half of its variable, so that the resource isn't
;; released, or another one is.
;; Out: A = 0, carry = clear
.proc CreateBar
    ;; The bytes of the variables.
    FRAME_SIZE = $12

    ;; The pointer to the menu bar's record.
    Bar = $01

    ;; The handle of the template, or 0.
    TemplateHandle = $05

    ;; The number of its resource, or 0.
    ResourceNumber = $09

    ;; The place in the template of the next menu's reference.
    TemplatePlace = $0D

    ;; The place in the record for the next menu's handle.
    BarPlace = $0F

    ;; The bytes for the handles.
    MenuBytes = $11

    ;; The pointer to the window, or 0.
    Owner = $1C

    ;; The reference to the template, and then the pointer to it.
    Reference = $20

    ;; The kind of the reference, and then of those to the menus.
    Kind = $24

    ;; The menu bar's handle.
    Result = $26

    ;; The template is a resource.
    FromResource:
    lda Reference
    sta ResourceNumber
    lda Reference + 2
    sta ResourceNumber
    pha
    pha
    pea RESOURCE_MENU_BAR
    lda Reference + 2
    pha
    lda Reference
    pha
    ldx #TOOL_CM_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    sta Reference
    pla
    sta Reference + 2

    ;; The reference is a handle: locks the block.
    FromHandle:
    lda Reference
    sta TemplateHandle
    lda Reference + 2
    sta TemplateHandle + 2
    ldy #HANDLE_ATTRIBUTES
    lda [TemplateHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [TemplateHandle],y
    dey
    dey
    lda [TemplateHandle],y
    sta Reference + 2
    lda [TemplateHandle]
    sta Reference

    ;; The reference is a pointer.
    FromPointer:
    ldy #BAR_TEMPLATE_FLAGS
    lda [Reference],y
    and #TITLE_KIND_MASK
    clc
    rol a
    rol a
    rol a
    sta Kind
    ldy #BAR_TEMPLATE_MENUS

    ;; Is there another menu?
    CountMenu:
    phy
    jsr LoadMenuReference
    bcs MakeRoom
    lda MenuBytes
    clc
    adc #4
    sta MenuBytes
    pla
    clc
    adc #4
    tay
    bra CountMenu

    ;; Has the record have room for the handles.
    MakeRoom:
    ply
    pha
    pha
    lda Result + 2
    pha
    lda Result
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    clc
    adc MenuBytes
    pha
    lda Result + 2
    pha
    lda Result
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    ldy #HANDLE_ATTRIBUTES
    lda [Result],y
    ora #ATTRIBUTE_LOCKED
    sta [Result],y
    dey
    dey
    lda [Result],y
    sta Bar + 2
    lda [Result]
    sta Bar
    lda #BAR_TEMPLATE_MENUS
    sta TemplatePlace
    lda #MENU_BAR_MENUS
    sta BarPlace

    ;; Makes the next menu.
    AnotherMenu:
    ldy TemplatePlace
    jsr LoadMenuReference
    bcs EndList
    pha
    pha
    ldy Kind
    phy
    pha
    phx
    ldx #TOOL_NEW_MENU2
    jsl ToolDispatcher
    ldy BarPlace
    pla
    sta [Bar],y
    iny
    iny
    pla
    sta [Bar],y
    iny
    iny
    sty BarPlace
    lda TemplatePlace
    clc
    adc #4
    sta TemplatePlace
    brl AnotherMenu

    ;; A 0 ends the list.
    EndList:
    ldy BarPlace
    lda #0
    sta [Bar],y
    iny
    iny
    sta [Bar],y
    lda TemplateHandle + 1
    beq Exit
    ldy #HANDLE_ATTRIBUTES
    lda [Result],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [Result],y
    lda [TemplateHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [TemplateHandle],y
    lda ResourceNumber
    bne ReleaseTemplate
    lda ResourceNumber + 2
    beq Exit

    ;; Releases the resource.
    ReleaseTemplate:
    pea RESOURCE_MENU_BAR
    lda ResourceNumber + 2
    pha
    lda ResourceNumber
    pha
    ldx #TOOL_CM_RELEASE_RESOURCE
    jsl ToolDispatcher

    ;; Gives the variables' place back, and ends the call.
    Exit:
    tsc
    clc
    adc #FRAME_SIZE
    tcs
    brl EndWithFiveWords
.endproc

;; Takes the reference to a menu from the template of a menu bar.
;; In: Y = its place in the template
;; Out: A = its high word, X = its low word, carry = set for the 0 that ends the list
.proc LoadMenuReference
    lda [CreateBar::Reference],y
    tax
    iny
    iny
    ora [CreateBar::Reference],y
    beq IsEnd
    lda [CreateBar::Reference],y
    clc
    rts

    ;; It is 0.
    IsEnd:
    sec
    rts
.endproc

;; NewMenuBar: makes a menu bar without menus, for the whole width of the screen or for a window.
;;
;; Most of the record comes from the tool set's block. The bar at the top of the screen also takes a number of lines
;; from the message <MESSAGE_HOT_LINES>, if there is one: a menu opens without the mouse's button when the mouse is in
;; them. The high word of the pointer to the message comes from a wrong place, a bug of Apple's: the code takes the
;; variable at $02 of the direct page, where the number 2 is meant.
;; Out: A = 0, carry = clear
.proc NewMenuBar
    ;; The pointer to the window, or 0.
    Owner = $0A

    ;; The menu bar's handle.
    Result = $0E

    ;; A handle, and the pointer to its block.
    Message = $EA

    jsr BeginMenuCall
    lda #MENU_BAR_RECORD_SIZE
    jsr NewMenuBlock
    sta Result,s
    sta MenuHandle
    txa
    sta Result + 2,s
    sta MenuHandle + 2
    jsr PushBarRecord
    pei (MenuHandle + 2)
    pei (MenuHandle)
    pea 0
    pea MENU_BAR_RECORD_SIZE
    ldx #TOOL_PTR_TO_HAND
    jsl ToolDispatcher
    jsr LoadMenuPointer
    lda Is640Columns
    bne HasStart
    ldy #MENU_BAR_TITLE_START
    lda [MenuPointer],y
    and #$FF80
    ora #5
    sta [MenuPointer],y

    ;; The bar has the start of the titles.
    HasStart:
    lda #GLOBALS_COLORS
    jsr PushBlockPointer
    ldy #MENU_BAR_COLORS
    pla
    sta [MenuPointer],y
    iny
    iny
    pla
    sta [MenuPointer],y
    lda Owner + 2,s
    ora Owner,s
    beq IsSystemBar
    lda Owner + 2,s
    ora #$8000
    bra StoreOwner

    ;; The port is the tool set's.
    IsSystemBar:
    jsr PushMenuPort
    pla
    sta Owner + 2,s
    pla

    ;; Stores the port.
    StoreOwner:
    sta Owner + 2,s
    ldy #MENU_BAR_PORT
    lda Owner,s
    sta [MenuPointer],y
    iny
    iny
    lda Owner + 2,s
    sta [MenuPointer],y
    bmi Exit
    lda #10
    jsr NewMenuBlock
    phx
    pha
    sta Message
    stx Message + 2
    pea GET_MESSAGE
    pea MESSAGE_HOT_LINES
    phx
    pha
    ldx #TOOL_MESSAGE_CENTER
    jsl ToolDispatcher
    bcs DisposeMessage
    ldy MenuBlock + 2
    lda [Message],y
    tay
    lda [Message]
    sta Message
    sty Message + 2
    jsr LoadMenuPointer
    ldy #6
    lda [Message],y
    ldy #MENU_BAR_VALUE
    sta [MenuPointer],y

    ;; Frees the block.
    DisposeMessage:
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Ends the call.
    Exit:
    brl EndWithLong
.endproc

;; Makes a block of A bytes for the program. A and X have its handle.
.proc NewMenuBlock
    ldy MenuUser
    ldx #0
    brl NewBlock
.endproc
