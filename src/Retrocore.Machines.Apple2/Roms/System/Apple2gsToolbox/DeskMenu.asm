; retrocore: style=strict
;; The Desk Manager's menu of the classic desk accessories ($B4E4-$BAA5).

.if ROM_VERSION = 3

.include "DeskAccessoriesRom03.asm"
.include "DeskMenuRom03.asm"
.include "NewAccessoriesRom03.asm"

.else

;; ChooseCDA: shows the menu, and runs the accessories that the user picks until Quit. Only the Desk Manager calls it.
;; The items are the Control Panel, the accessories of the list, and Quit.
;; Out: A = 0, carry = clear
;; Entry:
;;   EndMenu = ends the call, with the caller's data bank on the stack
.proc ChooseCDA
    phb
    pea (BANK_E0 >> 8) | (BANK_E0 >> 16)
    plb
    plb
    pea $FF
    pea 0
    ldx #TOOL_SET_OUT_GLOBALS
    jsl ToolDispatcher
    bcc SetOutput
    brk $01

    ;; Makes slot 3 the output, as <SaveAll> does.
    SetOutput:
    pea 0
    pea 0
    pea SLOT_80_COLUMNS
    ldx #TOOL_SET_OUTPUT_DEVICE
    jsl ToolDispatcher
    bcc WaitForSlot
    brk $02

    ;; Waits until slot 3 has its firmware 256 times in all.
    WaitForSlot:
    sep #%00110000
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
    sta SlotC3RomOff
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
    bcc SetWidth
    brk $03

    ;; Goes to 40 columns if the Control Panel has them.
    SetWidth:
    pea 0
    pea SETTING_COLUMNS
    ldx #TOOL_READ_B_PARAM
    jsl ToolDispatcher
    pla
    sta a:MenuColumns
    jsr SetWindow
    lda #CHARACTER_CLEAR
    jsr WriteMenuCharacter
    lda #CHARACTER_MOUSETEXT
    jsr WriteMenuCharacter
    lda a:MenuColumns
    bne DrawFrame
    lda #CHARACTER_40_COLUMNS
    jsr WriteMenuCharacter
    lda #0
    sta a:MenuColumn
    sta a:FrameLeft
    sta a:SideLeft
    lda #39
    sta a:SideRight

    ;; Draws the frame and the title.
    DrawFrame:
    jsr MoveTextCursor
    pea FIRMWARE_BANK >> 16
    pea MenuText
    ldx #TOOL_WRITE_C_STRING
    jsl ToolDispatcher
    jsr NextRow
    lda a:DeskStringTable
    sta DeskHandle
    lda a:DeskStringTable + 2
    sta DeskHandle + 2
    ldy #2
    lda [DeskHandle],y
    pha
    lda [DeskHandle]
    pha
    ldx #TOOL_WRITE_C_STRING
    jsl ToolDispatcher
    jsr NextRow
    pea FIRMWARE_BANK >> 16
    pea MenuTitleLine
    ldx #TOOL_WRITE_C_STRING
    jsl ToolDispatcher
    lda a:SideLeft
    sta a:MenuColumn
    jsr NextRow
    pea MENU_LINES

    ;; Draws the sides of a line.
    NextSide:
    plx
    dex
    bmi DrawKeys
    phx
    pea 'Z'
    ldx #TOOL_WRITE_CHAR
    jsl ToolDispatcher
    lda a:SideRight
    sta a:MenuColumn
    jsr MoveTextCursor
    pea '_'
    ldx #TOOL_WRITE_CHAR
    jsl ToolDispatcher
    lda a:SideLeft
    sta a:MenuColumn
    jsr NextRow
    bra NextSide

    ;; Draws the line with the keys and the last one.
    DrawKeys:
    lda a:DeskStringTable
    sta DeskHandle
    lda a:DeskStringTable + 2
    sta DeskHandle + 2
    ldy #DESK_STRING_KEYS * 4 + 2
    lda [DeskHandle],y
    pha
    dey
    dey
    lda [DeskHandle],y
    pha
    ldx #TOOL_WRITE_C_STRING
    jsl ToolDispatcher
    jsr NextRow
    pea FIRMWARE_BANK >> 16
    pea MenuBottomLine
    ldx #TOOL_WRITE_C_STRING
    jsl ToolDispatcher
    lda #CHARACTER_MOUSETEXT_OFF
    jsr WriteMenuCharacter
    lda #ITEM_QUIT
    sta a:SelectedItem
    clc
    lda a:FrameLeft
    adc #2
    sta a:MenuColumn
    clc
    lda a:FrameTop
    adc #4
    sta a:MenuRow
    sta a:FirstRow
    jsr MoveTextCursor
    lda a:AccessoryCount
    clc
    adc #5
    cmp a:QuitRowLimit
    bcc HaveRow
    lda a:QuitRowLimit

    ;; Quit goes to the line after the items, or to the last of the window.
    HaveRow:
    sta a:LastRow
    pea $FF
    pea ASCII_HIGH_BIT
    ldx #TOOL_SET_OUT_GLOBALS
    jsl ToolDispatcher
    jsr DrawItems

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
    and #$7F
    cmp #RETURN
    bne CheckUp
    jmp OpenSelected

    ;; The up arrow.
    CheckUp:
    cmp #KEY_UP
    beq GoUp
    cmp #LINE_FEED
    beq GoDown
    cmp #KEY_ESCAPE
    bne Beep
    brl GoToQuit

    ;; Another key rings the bell.
    Beep:
    lda #CHARACTER_BELL
    jsr WriteMenuCharacter
    brl NextKey

    ;; Goes to the item below.
    GoDown:
    rep #%00110000
    jsr MoveTextCursor
    ldy a:SelectedItem
    lda #0
    jsr DrawItem
    lda a:SelectedItem
    cmp #ITEM_QUIT
    bne CheckLast
    lda a:FirstRow
    sta a:MenuRow
    jsr MoveTextCursor
    lda #0
    bra ShowItem

    ;; After the last accessory comes Quit.
    CheckLast:
    inc a
    cmp a:AccessoryCount
    bcc MoveDown
    beq MoveDown
    lda #ITEM_QUIT

    ;; Moves the cursor down.
    MoveDown:
    pha
    lda a:MenuRow
    inc a
    sta a:MenuRow
    jsr MoveTextCursor
    pla
    bra ShowItem

    ;; Shows the new item inverse.
    ShowItem:
    sta a:SelectedItem
    tay
    lda #$00FF
    jsr DrawItem
    brl NextKey

    ;; Goes to the item above.
    GoUp:
    rep #%00110000
    jsr MoveTextCursor
    ldy a:SelectedItem
    lda #0
    jsr DrawItem
    lda a:SelectedItem
    bne MoveUp
    lda a:LastRow
    sta a:MenuRow
    jsr MoveTextCursor
    lda #ITEM_QUIT
    bra ShowItem

    ;; Moves the cursor up.
    MoveUp:
    lda a:MenuRow
    dec a
    sta a:MenuRow
    jsr MoveTextCursor
    lda a:SelectedItem
    cmp #ITEM_QUIT
    bne Previous
    lda a:AccessoryCount
    bra ShowItem

    ;; The item before this one.
    Previous:
    dec a
    bra ShowItem

    ;; Goes to Quit.
    GoToQuit:
    jsr MoveTextCursor
    ldy a:SelectedItem
    lda #0
    jsr DrawItem
    lda a:LastRow
    sta a:MenuRow
    jsr MoveTextCursor
    lda #ITEM_QUIT
    sta a:SelectedItem
    tay
    jsr DrawItem
    brl NextKey

    ;; Ends the call.
    EndMenu:
    sep #%00110000
    .a8
    .i8
    lda #INVERSE_FLAG_NORMAL
    sta InverseFlag
    rep #%00110000
    .a16
    .i16
    plb
    jmp Return0
.endproc

;; Moves the cursor to <MenuColumn> and <MenuRow>, with the Monitor's routine for the row.
.proc MoveTextCursor
    sep #%00110000
    .a8
    .i8
    lda a:MenuColumn
    sta CursorColumn
    lda a:MenuRow
    sta CursorRow
    rep #%00110000
    .a16
    .i16

    ; The routine's address, its registers, which don't matter, and the room for the results.
    pha
    pha
    pha
    pha
    pha
    pha
    pha
    pea SET_ROW
    ldx #TOOL_FW_ENTRY
    jsl ToolDispatcher
    pla
    pla
    pla
    pla
    rts
.endproc

;; Moves the cursor a row down.
.proc NextRow
    inc a:MenuRow
    jsr MoveTextCursor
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
    pea CharacterOut
    ldx #TOOL_FW_ENTRY
    jsl ToolDispatcher
    pla
    pla
    pla
    pla
    rts
.endproc

;; Sets the menu's places for 80 columns: the frame is 40 columns wide in the middle of the screen.
.proc SetWindow
    lda #4
    sta a:FirstRow
    lda #18
    sta a:LastRow
    lda #20
    sta a:MenuColumn
    sta a:SideLeft
    lda #59
    sta a:SideRight
    lda #0
    sta a:MenuRow
    lda #20
    sta a:FrameLeft
    lda #0
    sta a:FrameTop
    lda #18
    sta a:QuitRowLimit
    rts
.endproc

;; Runs the item that is selected and shows the menu again, or ends for Quit.
.proc OpenSelected
    rep #%00110000
    lda a:SelectedItem
    beq OpenControlPanel
    cmp #ITEM_QUIT
    beq GoQuit
    sep #%00110000
    .a8
    .i8

    ; Takes the caller's data bank off, because <ChooseCDA> pushes it again. A bug of Apple's: it is the menu's bank
    ; by then, so the caller gets $E0.
    plx
    rep #%00110000
    .a16
    .i16
    jsr OpenAccessory
    jmp ChooseCDA

    ;; The first item is the Control Panel.
    OpenControlPanel:
    sep #%00110000
    .a8
    .i8
    pla
    phb
    lda #0
    pha
    plb
    jsl ControlPanelVector
    plb
    rep #%00110000
    .a16
    .i16
    jmp ChooseCDA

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
    lda Keyboard
    bpl ReadKeyboard
    sta KeyboardStrobe
    rep #%00110000
    .a16
    .i16
    rts
.endproc

;; Waits for a key as an event, for a menu that came from an event.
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
    bne ReadKeyEvent
    lda a:DeskEvent + 2
    and #$FF
    rts
.endproc

;; The accessory that shows text page two, for programs that use it: the address of its record serves as a handle.
AlternateDisplay:
    .dword FIRMWARE_BANK + AlternateDisplayRecord

;; The record: the name with its length first, "Alternate Display Mode", and the address of the code.
AlternateDisplayRecord:
    .byte 22, $C1, $EC, $F4, $E5, $F2, $EE, $E1, $F4, $E5, $A0, $C4, $E9, $F3, $F0, $EC, $E1, $F9, $A0, $CD, $EF, $E4
    .byte $E5
    .dword FIRMWARE_BANK + ShowAlternateDisplay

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
    .a16
    .i16
    rtl
.endproc

;; InstallCDA: adds an accessory to the menu, up to 13 with the ROM's own.
;;
;; A bug of Apple's: the function uses eight bytes of the caller's direct page, from $3C on, and does not put them
;; back.
;; Out: A = 0 or the error, carry = set for an error
.proc InstallCDA
    lda AccessoryCount
    cmp #MAXIMUM_ACCESSORIES
    bcs Full
    phb
    pea (BANK_E0 >> 8) | (BANK_E0 >> 16)
    plb
    plb

    ; The list grows when less than 4 places are left.
    lda a:ListFree
    lsr a
    lsr a
    bne AddIt
    jsr GrowList

    ;; Puts the handle at the list's end.
    AddIt:
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    lda a:ListHandle
    sta DeskHandle
    lda a:ListHandle + 2
    sta DeskHandle + 2
    jsr GetFromHandle
    lda a:AccessoryCount
    asl a
    asl a
    tay
    lda 8,s
    sta [DeskPointer],y
    lda 10,s
    iny
    iny
    sta [DeskPointer],y
    inc a:AccessoryCount
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    dec a:ListFree
    plb
    jmp Return4

    ;; There is no more room in the menu. A bug of Apple's: the error should be in X, which has the call's number,
    ;; $0F05.
    Full:
    lda #ERROR_TOO_MANY_ACCESSORIES
    jmp Return4::WithError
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

;; Makes the list of the accessories 8 places longer.
.proc GrowList
    pea 0
    pea 0
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_GET_HANDLE_SIZE
    jsl ToolDispatcher
    pla
    sta DeskHandle
    pla
    sta DeskHandle + 2
    lda DeskHandle
    clc
    adc #ACCESSORIES_ADDED * HANDLE_SIZE
    sta DeskHandle
    lda DeskHandle + 2
    adc #0
    sta DeskHandle + 2
    lda DeskHandle + 2
    pha
    lda DeskHandle
    pha
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    lda a:ListFree
    clc
    adc #ACCESSORIES_ADDED
    sta a:ListFree
    rts
.endproc

;; Draws the menu's items, with Quit inverse.
.proc DrawItems
    jsr LockList
    lda a:MenuColumn
    pha
    clc
    adc #2
    sta a:MenuColumn
    pha
    jsr MoveTextCursor
    lda #0
    tay
    phy
    jsr DrawItem
    ldx a:AccessoryCount
    beq DrawQuit
    phx

    ;; Draws an accessory's name.
    NextItem:
    jsr NextRow
    lda 3,s
    inc a
    sta 3,s
    tay
    lda #0
    jsr DrawItem
    lda 1,s
    dec a
    sta 1,s
    bne NextItem
    tax
    ply

    ;; Draws Quit on the last line.
    DrawQuit:
    ply
    lda a:LastRow
    sta a:MenuRow
    pla
    sta a:MenuColumn
    jsr MoveTextCursor
    lda #$00FF
    ldy #ITEM_QUIT
    jsr DrawItem
    pla
    rts
.endproc

;; Draws an item's name at the cursor.
;; In: A = 0 for normal text, and anything else for inverse, Y = the item: 0 for the Control Panel, <ITEM_QUIT>, or an
;;   accessory from 1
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
    lda DeskPointer + 2
    pha
    lda DeskPointer
    pha
    ldx #TOOL_WRITE_LINE
    jsl ToolDispatcher
    rts
.endproc

;; Writes one of the texts of <DeskStringTable>.
;; In: Y = the place of the high word of the text's address
.proc DrawDeskString
    phy
    lda a:DeskStringTable
    sta DeskHandle
    lda a:DeskStringTable + 2
    sta DeskHandle + 2
    ply
    lda [DeskHandle],y
    pha
    dey
    dey
    lda [DeskHandle],y
    pha
    ldx #TOOL_WRITE_C_STRING
    jsl ToolDispatcher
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
    and #$FF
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

;; SetDAStrPtr: sets the menu's texts, and the handle of the first accessory, which is the alternate display.
;; Out: A = 0, carry = clear
.proc SetDAStrPtr
    phb
    lda DeskHandle
    pha
    lda DeskHandle + 2
    pha
    lda DeskPointer
    pha
    lda DeskPointer + 2
    pha
    lda #(BANK_E0 >> 8) | (BANK_E0 >> 16)
    pha
    plb
    plb
    lda 16,s
    sta a:DeskStringTable
    lda 18,s
    sta a:DeskStringTable + 2
    lda a:ListHandle + 2
    sta DeskHandle + 2
    pha
    lda a:ListHandle
    sta DeskHandle
    pha
    ldx #TOOL_H_LOCK
    jsl ToolDispatcher
    jsr GetFromHandle
    ldy #2
    lda 20,s
    sta [DeskPointer]
    lda 22,s
    sta [DeskPointer],y
    lda a:ListHandle + 2
    pha
    lda a:ListHandle
    pha
    ldx #TOOL_H_UNLOCK
    jsl ToolDispatcher
    pla
    sta DeskPointer + 2
    pla
    sta DeskPointer
    pla
    sta DeskHandle + 2
    pla
    sta DeskHandle
    plb
    jmp Return8
.endproc

;; GetDAStrPtr: gives the address of the table of the menu's texts.
;; Out: A = 0, carry = clear
.proc GetDAStrPtr
    lda DeskStringTable
    sta 7,s
    lda DeskStringTable + 2
    sta 9,s
    jmp Return0
.endproc

.endif
