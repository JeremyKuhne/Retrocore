; retrocore: style=strict
;; The menu of the classic desk accessories in ROM 03 ($CFA1-$D8A2). When there are more accessories than rows it
;; shows a part of them, and it moves with the arrow keys. The Apple key moves by a page.

;; The menu's frame, whose lines have MouseText letters, and its text. Each line ends with a 0.
MenuText:
    .byte $A0
    .res 38, $DF
    .byte $A0, 0

;; The title, "Desk Accessories".
MenuTitle:
    .byte "Z", $A0, "A", $A0, $C4, $E5, $F3, $EB, $A0, $C1, $E3, $E3, $E5, $F3, $F3, $EF, $F2, $E9, $E5, $F3, $A0
    .res 18, ' '
    .byte "_", 0

;; The line under the title.
MenuTitleLine:
    .byte "Z"
    .res 38, 'L'
    .byte "_", 0

;; "Select:" with two arrows, and "Open:" with the return's sign.
MenuKeys:
    .byte "Z", $A0, $D3, $E5, $EC, $E5, $E3, $F4, $BA, $A0, "J", $A0, "K"
    .res 17, $A0
    .byte $CF, $F0, $E5, $EE, $BA, $A0, "M", $A0, $A0, "_", 0

;; The last line.
MenuBottomLine:
    .byte $A0
    .res 38, 'L'
    .byte 0

;; What the row above the items has when there are more before them: "more" between diamonds.
MoreAbove:
    .byte "[[[", $A0, $ED, $EF, $F2, $E5, $A0, "[[[", 0

;; What the row below the items has when there are more after them.
MoreBelow:
    .byte "[[[", $A0, $ED, $EF, $F2, $E5, $A0, "[[[", 0

;; An empty row.
BlankItem:
    .res ITEM_WIDTH, $A0
    .byte 0

;; The addresses of the menu's title, of the names of the first and the last item, and of the line with the keys.
;; <SetDAStrPtr> can give others.
DeskStrings:
    .dword FIRMWARE_BANK + MenuTitle
    .dword FIRMWARE_BANK + ControlPanelName
    .dword FIRMWARE_BANK + QuitName
    .dword FIRMWARE_BANK + MenuKeys

;; "Control Panel".
ControlPanelName:
    .byte $C3, $EF, $EE, $F4, $F2, $EF, $EC, $A0, $D0, $E1, $EE, $E5, $EC, 0

;; "Quit".
QuitName:
    .byte $D1, $F5, $E9, $F4, 0

;; ChooseCDA: shows the menu, and runs the accessories that the user picks until Quit. Only the Desk Manager calls it.
;;
;; The items are the Control Panel, the accessories of the list, and Quit.
;; Out: A = 0, carry = clear
;; Entry:
;;   Redraw = shows the menu again, with the caller's data bank and the slots of <SlotArbiterVector> on the stack
;;   EndMenu = ends the call, with the same on the stack
.proc ChooseCDA
    phb
    lda #0
    sta FirstShown
    sta SelectedItem

    ; Selects slot 3's built-in port. The slots as they were go on the stack.
    lda #SLOT_80_COLUMNS
    jsl SlotArbiterVector
    phx

    ;; Draws the whole menu.
    Redraw:
    pea (BANK_E0 >> 8) | (BANK_E0 >> 16)
    plb
    plb
    jsr SetUpMenu
    pea $FF
    pea 0
    ldx #TOOL_SET_OUT_GLOBALS
    jsl ToolDispatcher
    pea 0
    pea 0
    pea SLOT_80_COLUMNS
    ldx #TOOL_SET_OUTPUT_DEVICE
    jsl ToolDispatcher
    sep #%00110000

    ;; Waits until slot 3 has its firmware 256 times in all.
    WaitForSlot:
    .a8
    .i8
    ldx #0

    ;; Looks for the bytes that say that it has Pascal entries.
    NextLook:
    lda a:SLOT_ROM_START + $0300 + PASCAL_ID_1
    cmp #PASCAL_ID_1_VALUE
    bne ShowSlot
    lda a:SLOT_ROM_START + $0300 + PASCAL_ID_2
    cmp #PASCAL_ID_2_VALUE
    bne ShowSlot
    inx
    bne NextLook
    bra StartOutput

    ;; Selects the built-in firmware.
    ShowSlot:
    sta a:SlotC3RomOff
    bra NextLook

    ;; Starts the device.
    StartOutput:
    lda #INVERSE_FLAG_NORMAL
    sta l:InverseFlag
    rep #%00110000
    .a16
    .i16
    pea TEXT_OUTPUT
    ldx #TOOL_INIT_TEXT_DEV
    jsl ToolDispatcher
    pea 0
    pea SETTING_COLUMNS
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla

    ; Goes to 40 columns if the Control Panel has them.
    and #$00FF
    sta a:MenuColumns
    bne DrawFrame
    lda #CHARACTER_40_COLUMNS
    jsr WriteMenuCharacter
    sep #%00100000
    .a8
    sta l:Store80Off
    sta l:Columns80Off
    rep #%00100000
    .a16
    lda #3
    sta a:ItemColumn
    lda #0
    sta a:MenuColumn

    ;; Draws the frame and the title.
    DrawFrame:
    lda #(FIRMWARE_BANK + MenuText) >> 8
    sta DeskPointer + 1
    lda #MenuText & $FFFF
    sta DeskPointer
    jsr DrawFrameText
    inc a:MenuRow
    lda a:DeskStringTable
    sta DeskHandle
    lda a:DeskStringTable + 2
    sta DeskHandle + 2
    ldy #2
    lda [DeskHandle],y
    sta DeskPointer + 2
    lda [DeskHandle]
    sta DeskPointer
    jsr DrawFrameText
    inc a:MenuRow
    lda #(FIRMWARE_BANK + MenuTitleLine) >> 8
    sta DeskPointer + 1
    lda #MenuTitleLine & $FFFF
    sta DeskPointer
    jsr DrawFrameText
    pea FRAME_SIDES
    lda a:MenuColumn
    pha

    ;; Draws the sides of a row, whose left column is on the stack.
    NextSide:
    lda 1,s
    sta a:MenuColumn
    inc a:MenuRow
    pla
    plx
    dex
    beq DrawKeys
    phx
    pha
    lda #'Z'
    jsr DrawMenuCharacter
    lda 1,s
    clc
    adc #FRAME_INNER_WIDTH
    sta a:MenuColumn
    lda #'_'
    jsr DrawMenuCharacter
    bra NextSide

    ;; Draws the line with the keys and the last one.
    DrawKeys:
    lda a:DeskStringTable
    sta DeskHandle
    lda a:DeskStringTable + 2
    sta DeskHandle + 2
    ldy #DESK_STRING_KEYS * 4 + 2
    lda [DeskHandle],y
    sta DeskPointer + 2
    dey
    dey
    lda [DeskHandle],y
    sta DeskPointer
    jsr DrawFrameText
    inc a:MenuRow
    lda #(FIRMWARE_BANK + MenuBottomLine) >> 8
    sta DeskPointer + 1
    lda #MenuBottomLine & $FFFF
    sta DeskPointer
    jsr DrawFrameText

    ; Without the Control Panel there is an item less.
    jsr IsPanelLocked
    lda a:AccessoryCount
    bcc HaveCount
    dec a

    ;; Quit goes to the row after the items, or to the last one.
    HaveCount:
    clc
    adc #FIRST_ITEM_ROW + 1
    cmp #LAST_ITEM_ROW
    bcc HaveRow
    lda #LAST_ITEM_ROW

    ;; Draws the items, and the selected one inverse.
    HaveRow:
    sta a:LastRow
    jsr DrawItems
    lda a:SelectedItem
    sec
    sbc a:FirstShown
    clc
    adc #FIRST_ITEM_ROW
    sta a:MenuRow
    lda a:ItemColumn
    sta a:MenuColumn
    lda #$00FF
    ldy a:SelectedItem
    jsr DrawItem

    ;; Waits for a key with the routine of <KeyReader>, which comes back at <HandleKey>.
    NextKey:
    per HandleKey - 1

    ; The reader's address less one, for the rts.
    lda a:KeyReader
    dec a
    pha

    ;; Goes there.
    GoToReader:
    rts

    ;; A has the key.
    HandleKey:
    and #$007F
    cmp #RETURN
    bne CheckUp
    jmp OpenSelected

    ;; The up arrow.
    CheckUp:
    cmp #KEY_UP
    bne CheckDown
    brl GoUp

    ;; The down arrow and Escape. The menu ignores any other key.
    CheckDown:
    cmp #LINE_FEED
    beq GoDown
    cmp #KEY_ESCAPE
    bne NextKey
    brl GoToQuit

    ;; Goes to the item below.
    GoDown:
    rep #%00110000
    ldy a:SelectedItem
    lda #0
    jsr DrawItem
    lda a:SelectedItem
    cmp #ITEM_QUIT
    bne CheckApple
    lda a:ItemColumn
    sta a:MenuColumn
    lda #ITEM_QUIT
    bra ShowItem

    ;; With the Apple key it goes down a page.
    CheckApple:
    lda a:KeyModifiers
    and #KEY_APPLE
    bne PageDown
    lda a:MenuRow
    cmp #LAST_ITEM_ROW
    bne Below
    brl ScrollDown

    ;; The item after this one is on the screen.
    Below:
    lda a:SelectedItem
    inc a
    cmp a:AccessoryCount
    bcc MoveDown
    beq MoveDown
    lda #ITEM_QUIT

    ;; Moves a row down.
    MoveDown:
    pha
    inc a:MenuRow
    pla

    ;; Selects the item in A and shows it inverse.
    ShowItem:
    sta a:SelectedItem
    tay
    lda #$00FF
    jsr DrawItem
    brl NextKey

    ;; Is the last item that shows selected already?
    PageDown:
    lda a:FirstShown
    clc
    adc #ITEMS_PER_PAGE
    cmp a:SelectedItem
    beq NextPage
    cmp a:AccessoryCount
    beq GoToLastRow
    bcc GoToLastRow
    lda #ITEM_QUIT

    ;; Selects the item in the last row.
    GoToLastRow:
    pha
    lda a:LastRow
    sta a:MenuRow
    lda a:ItemColumn
    sta a:MenuColumn
    pla
    bra ShowItem

    ;; The page starts after this one, as far as there are enough items.
    NextPage:
    inc a
    sta a:FirstShown
    clc
    adc #ITEMS_PER_PAGE
    cmp a:AccessoryCount
    bcc DrawNextPage
    beq DrawNextPage
    lda a:AccessoryCount
    sec
    sbc #ITEMS_BEFORE_QUIT
    bcs DrawLastPage
    lda #0

    ;; Draws the last page, and selects Quit.
    DrawLastPage:
    sta a:FirstShown
    jsr DrawItems
    lda #ITEM_QUIT
    pha

    ;; The item on the stack is in the last row.
    SelectLastRow:
    lda a:ItemColumn
    sta a:MenuColumn
    lda a:LastRow
    sta a:MenuRow
    pla
    bra ShowItem

    ;; Draws the next page, and selects its last item, which A has.
    DrawNextPage:
    pha
    jsr DrawItems
    bra SelectLastRow

    ;; Is the first item that shows selected already?
    PageUp:
    lda #FIRST_ITEM_ROW
    sta a:MenuRow
    lda a:ItemColumn
    sta a:MenuColumn
    lda a:FirstShown
    cmp a:SelectedItem
    beq PageBefore
    sta a:SelectedItem
    brl ShowItem

    ;; Goes a page back, or to the first item.
    PageBefore:
    sec
    sbc #ITEMS_PER_PAGE + 1
    bcc FromFirst

    ;; Draws the page, and selects its first item.
    DrawPageBefore:
    sta a:FirstShown
    sta a:SelectedItem
    jsr DrawItems
    lda #FIRST_ITEM_ROW
    sta a:MenuRow
    lda a:ItemColumn
    sta a:MenuColumn
    lda a:SelectedItem
    brl ShowItem

    ;; There isn't a full page before.
    FromFirst:
    lda #0
    bra DrawPageBefore

    ;; The items move up a row.
    ScrollDown:
    lda a:SelectedItem
    inc a
    cmp a:AccessoryCount
    bcc DrawScrolledDown
    beq DrawScrolledDown
    lda #ITEM_QUIT

    ;; Draws them, and selects the last one.
    DrawScrolledDown:
    sta a:SelectedItem
    inc a:FirstShown
    jsr DrawItems
    lda #LAST_ITEM_ROW
    sta a:MenuRow
    lda a:ItemColumn
    sta a:MenuColumn
    lda a:SelectedItem
    brl ShowItem

    ;; Goes to the item above. With the Apple key it goes up a page.
    GoUp:
    rep #%00110000
    ldy a:SelectedItem
    lda #0
    jsr DrawItem
    lda a:KeyModifiers
    and #KEY_APPLE
    beq Above
    brl PageUp

    ;; The Control Panel has nothing above it.
    Above:
    lda a:SelectedItem
    bne CheckRow
    lda a:ItemColumn
    sta a:MenuColumn
    lda #0
    brl ShowItem

    ;; Is it in the first row?
    CheckRow:
    lda a:MenuRow
    cmp #FIRST_ITEM_ROW
    beq ScrollUp
    dec a
    sta a:MenuRow
    lda a:SelectedItem
    cmp #ITEM_QUIT
    bne Previous
    lda a:AccessoryCount
    brl ShowItem

    ;; The items move down a row.
    ScrollUp:
    dec a:FirstShown
    dec a:SelectedItem
    jsr DrawItems
    lda #FIRST_ITEM_ROW
    sta a:MenuRow
    lda a:ItemColumn
    sta a:MenuColumn
    lda a:SelectedItem
    brl ShowItem

    ;; The item before this one.
    Previous:
    dec a
    brl ShowItem

    ;; Shows the last items, and selects Quit.
    GoToQuit:
    ldy a:SelectedItem
    lda #0
    jsr DrawItem
    lda a:AccessoryCount
    sec
    sbc #ITEMS_BEFORE_QUIT
    bcs DrawLastItems
    lda #0

    ;; Draws them.
    DrawLastItems:
    sta a:FirstShown
    lda #ITEM_QUIT
    sta a:SelectedItem
    jsr DrawItems
    lda a:LastRow
    sta a:MenuRow
    lda #ITEM_QUIT
    brl ShowItem

    ;; Puts the slots back and ends the call.
    EndMenu:
    sep #%00110000
    .a8
    .i8
    lda #INVERSE_FLAG_NORMAL
    sta InverseFlag
    rep #%00110000
    .a16
    .i16
    plx
    lda #SLOTS_BACK
    jsl SlotArbiterVector
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    plb
    jml FIRMWARE_BANK + Return0
.endproc

;; Sets the menu's places for 80 columns, locks the list, and turns 80 columns on.
.proc SetUpMenu
    lda #FRAME_COLUMN_80 + 3
    sta a:ItemColumn
    lda #FRAME_COLUMN_80
    sta a:MenuColumn
    lda #0
    sta a:MenuRow
    jsr LockList
    sep #%00100000
    .a8
    sta l:Columns80On
    sta l:Store80On
    lda l:SlotRomSelect
    and #SLOT_3_CARD_SELECTED
    bne Finish

    ; The built-in firmware has no line's address of a Pascal call to go back to.
    lda #0
    sta l:SavedTextBaseHigh

    ;; Returns.
    Finish:
    rep #%00100000
    .a16
    rts
.endproc

;; Runs the item that is selected and shows the menu again, or ends for Quit.
.proc OpenSelected
    rep #%00110000
    lda a:SelectedItem
    beq OpenControlPanel
    cmp #ITEM_QUIT
    beq GoQuit
    jsr OpenAccessory
    jmp ChooseCDA::Redraw

    ;; The first item is the Control Panel.
    OpenControlPanel:
    sep #%00110000
    .a8
    .i8
    lda #0
    pha
    plb
    jsl ControlPanelVector
    rep #%00110000
    .a16
    .i16
    jmp ChooseCDA::Redraw

    ;; The last item is Quit.
    GoQuit:
    jmp ChooseCDA::EndMenu
.endproc

;; Waits for a key.
;; Out: A = the key, with its high bit set
.proc ReadKeyboard
    sep #%00110000
    .a8
    .i8
    lda a:Keyboard
    bpl ReadKeyboard
    sta a:KeyboardStrobe
    rep #%00110000
    .a16
    .i16
    rts
.endproc

;; Waits for a key as an event, for a menu that came from an event. <SystemEvent> counts on its place after
;; <ReadKeyboard>.
;; Out: A = the key
.proc ReadKeyEvent
    pea 0
    pea $FFFF
    pea DeskEvent >> 16
    pea DeskEvent & $FFFF
    ldx #TOOL_GET_NEXT_EVENT
    jsl ToolDispatcher
    pla
    beq ReadKeyEvent
    lda a:DeskEvent
    cmp #EVENT_KEY_DOWN
    beq HaveKey
    cmp #EVENT_AUTO_KEY
    bne ReadKeyEvent

    ;; The key is in the event's message.
    HaveKey:
    lda a:DeskEvent + 2
    and #$00FF
    rts
.endproc

;; The accessory that shows text page two, for programs that use it: the address of its record serves as a handle.
AlternateDisplay:
    .dword FIRMWARE_BANK + AlternateDisplayRecord

;; The record: the name with its length first, "Alternate Display Mode", and the addresses of the code and of the
;; shutdown, which does nothing.
AlternateDisplayRecord:
    .byte 22, $C1, $EC, $F4, $E5, $F2, $EE, $E1, $F4, $E5, $A0, $C4, $E9, $F3, $F0, $EC, $E1, $F9, $A0, $CD, $EF, $E4
    .byte $E5
    .dword FIRMWARE_BANK + ShowAlternateDisplay
    .dword FIRMWARE_BANK + ShowAlternateDisplay::Finish

;; Turns the alternate display on or off.
.proc ShowAlternateDisplay
    sep #%00110000
    .a8
    .i8
    phb
    lda #0
    pha
    plb
    jsl AlternateDisplayVector
    plb
    rep #%00110000

    ;; The accessory's shutdown.
    Finish:
    .a16
    .i16
    rtl
.endproc

;; Draws the menu's items from <FirstShown> on, none of them inverse, and Quit if it shows.
.proc DrawItems
    lda a:ItemColumn
    sta a:MenuColumn
    lda #FIRST_ITEM_ROW - 1
    sta a:MenuRow

    ; Without the Control Panel the first item is an accessory.
    jsr IsPanelLocked
    bcc DrawTop
    lda a:SelectedItem
    bne CheckFirst
    inc a
    sta a:SelectedItem
    sta a:FirstShown

    ;; Has <FirstShown> the Control Panel?
    CheckFirst:
    lda a:FirstShown
    bne DrawTop
    inc a
    sta a:FirstShown

    ;; Do items come before the first row's?
    DrawTop:
    lda a:FirstShown
    bne CheckMore
    lda #(FIRMWARE_BANK + BlankItem) >> 8
    sta DeskPointer + 1
    lda #BlankItem & $FFFF
    sta DeskPointer
    jsr DrawMenuText
    lda a:ItemColumn
    sta a:MenuColumn
    inc a:MenuRow
    lda #(FIRMWARE_BANK + BlankItem) >> 8
    sta DeskPointer + 1
    lda #BlankItem & $FFFF
    sta DeskPointer
    jsr DrawMenuText
    lda a:ItemColumn
    sta a:MenuColumn
    lda #0
    ldy #0
    jsr DrawItem
    inc a:MenuRow
    ldy #1
    bra CountItems

    ;; Without the Control Panel, item 1 is the first one.
    CheckMore:
    jsr IsPanelLocked
    bcc DrawMore
    lda a:FirstShown
    cmp #1
    bne DrawMore
    lda #(FIRMWARE_BANK + BlankItem) >> 8
    sta DeskPointer + 1
    lda #BlankItem & $FFFF
    sta DeskPointer
    jsr DrawMenuText
    bra StartItems

    ;; There are more.
    DrawMore:
    lda #(FIRMWARE_BANK + MoreAbove) >> 8
    sta DeskPointer + 1
    lda #MoreAbove & $FFFF
    sta DeskPointer
    jsr DrawFrameText

    ;; The first accessory goes to the first row.
    StartItems:
    lda a:ItemColumn
    sta a:MenuColumn
    inc a:MenuRow
    ldy a:FirstShown

    ;; How many accessories show? The word on the stack is 0 when Quit shows after them.
    CountItems:
    lda #0
    pha
    lda a:AccessoryCount
    sec
    sbc a:FirstShown
    tax
    lda a:FirstShown
    bne CountFrom
    cpx #ITEMS_BEFORE_QUIT
    bcc DrawNames
    beq DrawNames
    ldx #ITEMS_PER_PAGE
    lda #$FFFF
    sta 1,s
    bra DrawNames

    ;; The first row has an accessory.
    CountFrom:
    inx
    cpx #ITEMS_PER_PAGE + 1
    bcc DrawNames
    ldx #ITEMS_PER_PAGE + 1
    lda #$FFFF
    sta 1,s

    ;; Draws their names, and then Quit with an empty row after it.
    DrawNames:
    jsr DrawAccessories
    lda a:ItemColumn
    sta a:MenuColumn
    pla
    bne DrawMoreBelow
    lda a:LastRow
    sta a:MenuRow
    lda a:ItemColumn
    sta a:MenuColumn
    lda #(FIRMWARE_BANK + BlankItem) >> 8
    sta DeskPointer + 1
    lda #BlankItem & $FFFF
    sta DeskPointer
    jsr DrawMenuText
    lda a:ItemColumn
    sta a:MenuColumn
    lda #0
    ldy #ITEM_QUIT
    jsr DrawItem
    inc a:MenuRow
    lda #(FIRMWARE_BANK + BlankItem) >> 8
    sta DeskPointer + 1
    lda #BlankItem & $FFFF
    sta DeskPointer
    jsr DrawMenuText
    bra Finish

    ;; There are more after them.
    DrawMoreBelow:
    lda #(FIRMWARE_BANK + BlankItem) >> 8
    sta DeskPointer + 1
    lda #BlankItem & $FFFF
    sta DeskPointer
    jsr DrawMenuText
    lda a:ItemColumn
    sta a:MenuColumn
    lda #(FIRMWARE_BANK + MoreBelow) >> 8
    sta DeskPointer + 1
    lda #MoreBelow & $FFFF
    sta DeskPointer
    jsr DrawFrameText

    ;; Returns.
    Finish:
    rts
.endproc

;; Draws accessories' names from the cursor's row on, with spaces after each.
;; In: X = the count of them, Y = the first
.proc DrawAccessories
    inx

    ;; Draws a name.
    NextItem:
    dex
    beq Finish
    phx
    phy
    lda a:ItemColumn
    sta a:MenuColumn
    ply
    phy
    lda #0
    jsr DrawItem
    clc
    adc a:MenuColumn
    sta a:MenuColumn

    ;; Is the item's end reached?
    NextSpace:
    lda a:ItemColumn
    clc
    adc #ITEM_WIDTH
    cmp a:MenuColumn
    beq NextRow
    lda #$A0
    jsr DrawMenuCharacter
    inc a:MenuColumn
    bra NextSpace

    ;; Goes on to the next item and row.
    NextRow:
    inc a:MenuRow
    ply
    plx
    iny
    bra NextItem

    ;; Returns.
    Finish:
    rts
.endproc

;; Looks if the jumper S1 on the board removes the Control Panel from the menu (the technical notes' changes to the
;; *Hardware Reference*, "Control Panel Control Jumper"). The ADB microcontroller reads it.
;; Out: carry = set if it does
;; Keeps: A, X, Y
.proc IsPanelLocked
    pha
    phx
    phy
    pea MicroMemoryByte >> 16
    pea MicroMemoryByte & $FFFF
    pea FIRMWARE_BANK >> 16
    pea JumperAddress
    pea READ_MICRO_MEMORY
    ldx #TOOL_READ_KEY_MICRO_MEM
    jsl ToolDispatcher
    lda MicroMemoryByte
    and #MICRO_PANEL_LOCKED
    beq NotLocked
    sec
    bra Finish

    ;; The Control Panel is there.
    NotLocked:
    clc

    ;; Returns.
    Finish:
    ply
    plx
    pla
    rts
.endproc

;; The address in the microcontroller's memory of the byte with <MICRO_PANEL_LOCKED>.
JumperAddress:
    .dword $E8

;; <DeskBootInit> calls this. It does nothing.
.proc FinishBoot
    rts
.endproc

;; Writes a character with <CharacterOut>.
;; In: A = the character
.proc WriteMenuCharacter
    pea 0
    pea 0
    pea 0
    pea 0
    pha
    pea 0
    pea 0
    pea CharacterOut & $FFFF
    ldx #TOOL_FW_ENTRY
    jsl ToolDispatcher
    pla
    pla
    pla
    pla
    rts
.endproc

;; Puts a character on the screen at <MenuColumn> and <MenuRow>.
;; In: A = the character
.proc DrawMenuCharacter
    and #$00FF
    pha
    jsr FindPlace
    ldx a:ScreenPlace
    cpx #SCREEN_PLACE_AUXILIARY
    bcs Auxiliary
    lda l:TEXT_PAGE,x
    and #$FF00
    ora 1,s
    sta l:TEXT_PAGE,x
    bra Finish

    ;; The column is in bank $01.
    Auxiliary:
    txa
    and #SCREEN_PLACE_AUXILIARY - 1
    tax
    lda $010000 + TEXT_PAGE,x
    and #$FF00
    ora 1,s
    sta $010000 + TEXT_PAGE,x

    ;; Returns.
    Finish:
    pla
    rts
.endproc

;; Finds the place of <MenuColumn> and <MenuRow> on the text page. In 80 columns an even column is in bank $01.
;; Out: ScreenPlace = the place
.proc FindPlace
    lda a:MenuRow
    asl a
    tax
    lda FIRMWARE_BANK + RowOffsets,x
    sta a:ScreenPlace

    ; In 40 columns the items are at column 3.
    lda a:ItemColumn
    cmp #4
    bcc In40Columns
    lda a:MenuColumn
    pha
    lsr a
    clc
    adc a:ScreenPlace
    sta a:ScreenPlace
    pla
    lsr a
    bcs Odd
    lda a:ScreenPlace
    ora #SCREEN_PLACE_AUXILIARY
    sta a:ScreenPlace

    ;; An odd column is in bank $00.
    Odd:
    bra Finish

    ;; Each column has a byte of its own.
    In40Columns:
    lda a:MenuColumn
    clc
    adc a:ScreenPlace
    sta a:ScreenPlace

    ;; Returns.
    Finish:
    rts
.endproc

;; The place of each row's start on the text page.
RowOffsets:
    .word $0000, $0080, $0100, $0180, $0200, $0280, $0300, $0380
    .word $0028, $00A8, $0128, $01A8, $0228, $02A8, $0328, $03A8
    .word $0050, $00D0, $0150, $01D0, $0250, $02D0, $0350, $03D0

;; Draws an accessory's name at the cursor, normal or inverse as <InverseFlag> says.
;; In: DeskPointer = the name, with its length first
.proc DrawMenuName
    lda [DeskPointer]
    and #$3F
    inc a
    pha
    ldy #1

    ;; Normal characters have the high bit.
    NextCharacter:
    lda [DeskPointer],y
    bit InverseFlag - 1
    bmi Normal
    and #$007F

    ; An inverse capital is a code below $20.
    pha
    and #$0020
    bne GoOn
    pla
    and #$00BF
    pha

    ;; It is drawn as it is.
    GoOn:
    pla
    bra DrawIt

    ;; Sets the high bit.
    Normal:
    ora #$0080

    ;; Draws it.
    DrawIt:
    phy
    jsr DrawMenuCharacter
    inc a:MenuColumn
    ply
    iny
    tya
    cmp 1,s
    bne NextCharacter
    pla
    rts
.endproc

;; Draws a text at the cursor, normal or inverse as <InverseFlag> says, and moves the cursor back to its start.
;; In: DeskPointer = the text, which ends with a 0
;; Out: A = 0
;; Entry:
;;   Finish = moves the cursor back to the column on the stack
.proc DrawMenuText
    ldx a:MenuColumn
    phx
    ldy #0

    ;; Normal characters have the high bit.
    NextCharacter:
    lda [DeskPointer],y
    and #$00FF
    beq Finish
    bit InverseFlag - 1
    bmi Normal
    and #$007F

    ; An inverse capital is a code below $20.
    pha
    and #$0020
    bne GoOn
    pla
    and #$00BF
    pha

    ;; It is drawn as it is.
    GoOn:
    pla
    bra DrawIt

    ;; Sets the high bit.
    Normal:
    ora #$0080

    ;; Draws it.
    DrawIt:
    phy
    jsr DrawMenuCharacter
    inc a:MenuColumn
    ply
    iny
    bra NextCharacter

    ;; The text ends.
    Finish:
    plx
    stx a:MenuColumn
    rts
.endproc

;; Draws a text with MouseText at the cursor as it is, and moves the cursor back to its start.
;; In: DeskPointer = the text, which ends with a 0
;; Out: A = 0
.proc DrawFrameText
    ldx a:MenuColumn
    phx
    ldy #0

    ;; Draws a character.
    NextCharacter:
    lda [DeskPointer],y
    and #$00FF
    beq DrawMenuText::Finish
    phy
    jsr DrawMenuCharacter
    inc a:MenuColumn
    ply
    iny
    bra NextCharacter
.endproc

;; Draws an item's name at the cursor.
;; In: A = 0 for normal text, and anything else for inverse, Y = the item: 0 for the Control Panel, <ITEM_QUIT>, or an
;;   accessory from 1
;; Out: A = the length of an accessory's name
.proc DrawItem
    cmp #0
    bne Inverse
    sep #%00110000
    .a8
    .i8
    lda #INVERSE_FLAG_NORMAL
    sta InverseFlag
    rep #%00110000
    .a16
    .i16
    bra CheckItem

    ;; The item is the selected one.
    Inverse:
    sep #%00110000
    .a8
    .i8
    lda #INVERSE_FLAG_INVERSE
    sta InverseFlag
    rep #%00110000

    ;; Is it the Control Panel?
    CheckItem:
    .a16
    .i16
    cpy #0
    bne CheckQuit
    ldy #DESK_STRING_CONTROL_PANEL * 4 + 2
    jsr DrawDeskString
    rts

    ;; Is it Quit?
    CheckQuit:
    cpy #ITEM_QUIT
    bne DrawAccessory
    ldy #DESK_STRING_QUIT * 4 + 2
    jsr DrawDeskString
    rts

    ;; Draws the name from the accessory's record.
    DrawAccessory:
    lda a:ListAddress
    sta DeskPointer
    lda a:ListAddress + 2
    sta DeskPointer + 2
    tya
    dec a
    asl a
    asl a
    tay
    lda [DeskPointer],y
    sta DeskHandle
    iny
    iny
    lda [DeskPointer],y
    sta DeskHandle + 2
    jsr GetFromHandle
    lda a:MenuColumn
    pha
    jsr DrawMenuName
    pla
    sta a:MenuColumn
    lda [DeskPointer]
    and #$3F
    rts
.endproc

;; Draws one of the texts of <DeskStringTable>.
;; In: Y = the place of the high word of the text's address
.proc DrawDeskString
    phy
    lda a:DeskStringTable
    sta DeskHandle
    lda a:DeskStringTable + 2
    sta DeskHandle + 2
    ply
    lda [DeskHandle],y
    sta DeskPointer + 2
    dey
    dey
    lda [DeskHandle],y
    sta DeskPointer
    jsr DrawMenuText
    rts
.endproc

;; Locks the list of the accessories, and gets its address in <ListAddress>.
.proc LockList
    lda a:ListHandle + 2
    pha
    sta DeskHandle + 2
    lda a:ListHandle
    pha
    sta DeskHandle
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    jsr GetFromHandle
    lda DeskPointer
    sta a:ListAddress
    lda DeskPointer + 2
    sta a:ListAddress + 2
    rts
.endproc

;; Runs an accessory of the list, whose own rtl returns to the caller.
;; In: A = the accessory, from 1
.proc OpenAccessory
    sei
    tay
    sep #%00110000
    .a8
    .i8
    lda #INVERSE_FLAG_NORMAL
    sta InverseFlag
    rep #%00110000
    .a16
    .i16
    lda a:ListAddress
    sta DeskPointer
    lda a:ListAddress + 2
    sta DeskPointer + 2
    tya
    dec a
    asl a
    asl a
    tay
    lda [DeskPointer],y
    sta DeskHandle
    iny
    iny
    lda [DeskPointer],y
    sta DeskHandle + 2
    jsr GetFromHandle

    ; The code's address is after the name.
    lda [DeskPointer]
    and #$00FF
    tay
    iny
    phk
    per Back - 1
    lda [DeskPointer],y
    tax
    iny
    iny
    lda [DeskPointer],y
    sep #%00100000
    .a8
    pha
    rep #%00110000
    .a16
    dex
    phx
    cli
    rtl

    ;; The accessory comes back here.
    Back:
    rts
.endproc

;; Gets the address from a handle.
;; In: DeskHandle = the handle
;; Out: DeskPointer = the address
.proc GetFromHandle
    ldy #2
    lda [DeskHandle]
    sta DeskPointer
    lda [DeskHandle],y
    sta DeskPointer + 2
    rts
.endproc
