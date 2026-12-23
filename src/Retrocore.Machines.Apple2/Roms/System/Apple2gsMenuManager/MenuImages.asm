; retrocore: style=strict
;; The routines that push pointers to the tool set's block, draw the logo, and exchange a menu's pixels with the
;; screen's.

;; Pushes the pointer to the rectangle that a new menu bar has, under the return address.
.proc PushBarRectangle
    lda #GLOBALS_BAR_BOX
    bra PushBlockPointer
.endproc

;; Pushes the pointer to the string with the mark.
.proc PushMarkText
    lda #GLOBALS_MARK_TEXT
    bra PushBlockPointer
.endproc

;; Pushes the pointer to the string with the key.
.proc PushKeyText
    lda #GLOBALS_KEY_TEXT
    bra PushBlockPointer
.endproc

;; Pushes the pointer to the logo's pixels.
.proc PushLogoPixels
    lda #GLOBALS_LOGO_PIXELS
    bra PushBlockPointer
.endproc

;; Pushes the pointer to the color table of the stripes.
.proc PushLineColors
    lda #GLOBALS_LINE_COLORS
    bra PushBlockPointer
.endproc

;; Pushes the pointer to the record that a new menu bar starts with.
.proc PushBarRecord
    lda #GLOBALS_BAR
    bra PushBlockPointer
.endproc

;; Pushes the pointer to the tool set's port.
.proc PushMenuPort
    lda #GLOBALS_PORT
.endproc

;; Pushes the pointer to a place in the tool set's block, under the return address.
;; In: A = the place
.proc PushBlockPointer
    plx
    ldy MenuBlock + 2
    clc
    adc MenuBlock
    bcc Push
    iny

    ;; A and Y have the pointer.
    Push:
    phy
    pha
    phx
    rts
.endproc

;; Closes the tool set's port.
.proc CloseMenuPort
    jsr PushMenuPort
    ldx #TOOL_CLOSE_PORT
    jsl ToolDispatcher
    rts
.endproc

;; Pushes the pointer to the pattern of the background.
;; In: A = 0 for one that isn't highlighted
.proc PushStatePattern
    ldy NormalColors
    tax
    beq HasColors
    ldy SelectedColors

    ;; Y has the colors.
    HasColors:
    tya
.endproc

;; Pushes the pointer to the pattern of a color, under the return address.
;; In: A = the color, in bits 4 to 7
.proc PushColorPattern
    ply
    pea FIRMWARE_BANK >> 16
    and #$00F0
    asl a
    adc #MenuPatterns & $FFFF
    pha
    phy
    rts
.endproc

;; Makes the pixels of the apple for the screen's resolution, on a background of a color.
;; In: A = the color, in bits 4 to 7
.proc MakeLogo
    ;; The pointer to the pixels.
    LogoPointer = $EA

    ;; Two bytes of the color.
    Background = $EE

    ;; The address of the pixels that keep the background.
    MaskPlace = $F0

    ;; The address of the pixels with the apple's color.
    ColorPlace = $F2

    and #$00F0
    asl a
    tay
    lda a:MenuPatterns,y
    sta Background
    jsr PushLogoPixels
    pla
    sta LogoPointer
    pla
    sta LogoPointer + 2
    lda #LogoMask320 & $FFFF
    sta MaskPlace
    lda #LogoPixels320 & $FFFF
    sta ColorPlace
    ldy #$3E
    lda ScreenRecord
    and #MODE_640
    beq NextWord
    lda #LogoMask640 & $FFFF
    sta MaskPlace
    lda #LogoPixels640 & $FFFF
    sta ColorPlace
    ldy #$1E

    ;; Makes the next word.
    NextWord:
    lda Background
    and (MaskPlace),y
    ora (ColorPlace),y
    sta [LogoPointer],y
    dey
    dey
    bpl NextWord
    rts
.endproc

;; Fills a rectangle and draws its outline.
;; In: A = the low word of the pointer to it, X = the high word, Y = the color
.proc FillAndFrame
    phx
    pha
    phx
    pha
    tya
    jsr PushColorPattern
    ldx #TOOL_FILL_RECT
    jsl ToolDispatcher
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    rts
.endproc

;; Draws the text at <TextPointer>.
;; In: X = the column, Y = the base line
.proc DrawTextAt
    phx
    phy
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    pei (TextPointer + 2)
    pei (TextPointer)
    ldx #TOOL_DRAW_STRING
    jsl ToolDispatcher
    rts
.endproc

;; Exchanges the pixels in the menu's rectangle with those in the block <SavedScreen>. If the block doesn't have the
;; menu's, it only gets the screen's.
;;
;; A line's words are in the block from right to left. The menu's shadow starts 4 lines below its top and doesn't
;; reach the left end of the last line: the pixels of the screen there are put back at the end.
;; Out: A = 0 if the menu has to be drawn
.proc ExchangeScreen
    ;; The screen's pixels at the left end of the last line.
    BottomLeft = $01

    ;; Those at the right end of the fourth line.
    CornerRow3 = $03

    ;; The third line.
    CornerRow2 = $05

    ;; The second line.
    CornerRow1 = $07

    ;; The first line.
    CornerRow0 = $09

    ;; The rectangle's top, or 0 for one above the screen.
    FirstRow = $28

    ;; The rectangle's left side, or 0.
    FirstColumn = $2A

    ;; Pixels from the block, or an address on the screen.
    Pixels = $EA

    ;; Pixels from the screen, or a column.
    ScreenPixels = $EC

    ;; The pixels of the first word that are in the rectangle.
    LeftMask = $EE

    ;; The pixels of the last word that are in it, and later those of a corner.
    RightMask = $F0

    ;; The pixels of the first word that aren't.
    LeftOutside = $F2

    ;; The pixels of the last word that aren't.
    RightOutside = $F4

    ;; The address of the line on the screen.
    LinePlace = $F6

    ;; The bytes of a line less 2.
    LineBytes = $F8

    ;; How many lines are left.
    LinesLeft = $FA

    ;; The pointer to the block.
    SavedPointer = $FC

    lda MenuTop
    sta FirstRow
    bpl HasTop
    stz FirstRow

    ;; The top is on the screen.
    HasTop:
    lda MenuLeft
    sta FirstColumn
    bpl HasLeft
    stz FirstColumn

    ;; The left side is on the screen.
    HasLeft:
    ldx #TOOL_HIDE_CURSOR
    jsl ToolDispatcher
    ldy #HANDLE_BLOCK + 2
    lda [SavedScreen],y
    sta SavedPointer + 2
    lda [SavedScreen]
    sta SavedPointer
    lda Is640Columns
    bne Is640
    lda FirstColumn

    ; The words have 4 pixels on a screen of 320 columns.
    and #$FFFC
    sta LineBytes
    lda MenuRight
    tax
    and #3
    beq HasEnd320
    txa
    and #$FFFC
    clc
    adc #4
    tax

    ;; X has the end.
    HasEnd320:
    txa
    sec
    sbc LineBytes
    bra HasBytes

    ;; The words have 8 pixels.
    Is640:
    lda FirstColumn
    and #$FFF8
    sta LineBytes
    lda MenuRight
    tax
    and #7
    beq HasEnd640
    txa
    and #$FFF8
    clc
    adc #8
    tax

    ;; X has the end.
    HasEnd640:
    txa
    sec
    sbc LineBytes
    lsr a

    ;; A has twice the bytes.
    HasBytes:
    lsr a
    dec a
    dec a
    sta LineBytes
    ldy #SAVED_BYTES
    sta [SavedPointer],y
    lda MenuBottom
    sec
    sbc FirstRow
    sta LinesLeft
    ldy #SAVED_LINES
    sta [SavedPointer],y
    lda FirstColumn
    and #$FFFC
    ldx Is640Columns
    beq HasFirst
    and #$FFF8
    lsr a

    ;; A has twice the place of the first word in its line.
    HasFirst:
    lsr a
    tax
    lda FirstRow
    asl a
    tay
    txa
    clc
    adc [LineAddresses],y
    sta LinePlace
    ldy #SAVED_ADDRESS
    sta [SavedPointer],y

    ; The screen's bank is the data bank.
    phb
    ldy #GLOBALS_PORT_PIXELS + 2
    lda [MenuBlock],y
    xba
    pha
    plb
    plb
    lda [SavedPointer]
    bne HasMenu
    ldy #SAVED_PIXELS

    ;; Copies a line of the screen to the block.
    CopyLine:
    ldx LineBytes

    ;; Copies a word.
    CopyWord:
    phy
    txy
    lda (LinePlace),y
    ply
    sta [SavedPointer],y
    iny
    iny
    dex
    dex
    bpl CopyWord
    lda LinePlace
    clc
    adc #SCREEN_LINE_BYTES
    sta LinePlace
    dec LinesLeft
    bne CopyLine
    ldy #0
    brl Finish

    ;; The block has the menu's pixels: keeps those of the corners.
    HasMenu:
    lda MenuRight
    sec
    sbc #2
    ldx Is640Columns
    beq HasShadow
    sbc #2

    ;; A has the column where the shadow starts.
    HasShadow:
    lsr a
    txy
    beq HasByte
    lsr a

    ;; A has its byte.
    HasByte:
    tax
    lda FirstRow
    asl a
    tay
    txa
    clc
    adc [LineAddresses],y
    tay
    lda a:0,y
    pha
    lda a:SCREEN_LINE_BYTES,y
    pha
    lda 2 * SCREEN_LINE_BYTES,y
    pha
    lda 3 * SCREEN_LINE_BYTES,y
    pha
    lda FirstColumn
    lsr a
    ldx Is640Columns
    beq HasLeftByte
    lsr a

    ;; A has the byte of the first column.
    HasLeftByte:
    tax
    lda MenuBottom
    dec a
    asl a
    tay
    txa
    clc
    adc [LineAddresses],y
    tay
    lda a:0,y
    pha
    lda FirstColumn
    and #7
    ldy Is640Columns
    bne HasLeftPixel
    and #3
    asl a

    ;; A has the place of the first column in its word.
    HasLeftPixel:
    asl a
    tax
    lda FIRMWARE_BANK + LeftMasks,x
    sta LeftMask
    eor #$FFFF
    sta LeftOutside
    lda MenuRight
    dec a
    and #7
    tyx
    bne HasRightPixel
    and #3
    asl a
    inc a

    ;; A has the place of the last column in its word.
    HasRightPixel:
    asl a
    tax
    lda FIRMWARE_BANK + RightMasks,x
    sta RightMask
    eor #$FFFF
    sta RightOutside
    ldy #SAVED_PIXELS

    ;; Exchanges a line, first the word at the right.
    SwapLine:
    ldx LineBytes
    lda [SavedPointer],y
    and RightMask
    sta Pixels
    phy
    txy
    lda (LinePlace),y
    sta ScreenPixels
    and RightOutside
    ora Pixels
    sta (LinePlace),y
    lda ScreenPixels
    ply
    sta [SavedPointer],y
    iny
    iny
    dex
    dex

    ;; Exchanges a word.
    SwapWord:
    lda [SavedPointer],y
    sta Pixels
    phy
    txy
    lda (LinePlace),y
    sta ScreenPixels
    lda Pixels
    sta (LinePlace),y
    lda ScreenPixels
    ply
    sta [SavedPointer],y
    iny
    iny
    dex
    dex
    bne SwapWord
    lda [SavedPointer],y
    and LeftMask
    sta Pixels
    phy
    txy
    lda (LinePlace),y
    sta ScreenPixels
    and LeftOutside
    ora Pixels
    sta (LinePlace),y
    lda ScreenPixels
    ply
    sta [SavedPointer],y
    iny
    iny
    lda LinePlace
    clc
    adc #SCREEN_LINE_BYTES
    sta LinePlace
    dec LinesLeft
    bne SwapLine

    ; Puts the pixels at the left end of the last line back.
    lda FirstColumn
    sta ScreenPixels
    lsr a
    ldx Is640Columns
    beq HasCornerByte
    lsr a

    ;; A has the byte of the first column.
    HasCornerByte:
    tax
    lda MenuBottom
    dec a
    asl a
    tay
    txa
    clc
    adc [LineAddresses],y
    sta Pixels
    lda ScreenPixels
    ldx Is640Columns
    bne Corner640
    ldx #2
    and #1
    beq HasCornerMask
    ldx #6
    bra HasCornerMask

    ;; The word's place depends on two bits of the column.
    Corner640:
    and #3
    asl a
    tax

    ;; X has the place of the mask.
    HasCornerMask:
    lda FIRMWARE_BANK + RightMasks + 8,x
    sta RightMask
    eor #$FFFF
    sta RightOutside
    lda BottomLeft,s
    and RightMask
    sta BottomLeft,s
    ldy Pixels
    lda a:0,y
    and RightOutside
    ora BottomLeft,s
    sta a:0,y

    ; Puts the pixels at the right end of the first four lines back.
    lda MenuRight
    sec
    sbc #2
    ldx Is640Columns
    beq HasShadowColumn
    sbc #2

    ;; A has the column where the shadow starts.
    HasShadowColumn:
    sta ScreenPixels
    lsr a
    txy
    beq HasShadowByte
    lsr a

    ;; A has its byte.
    HasShadowByte:
    tax
    lda FirstRow
    asl a
    tay
    txa
    clc
    adc [LineAddresses],y
    sta Pixels
    lda ScreenPixels
    ldx Is640Columns
    bne HasShadowPixel
    and #1
    asl a

    ;; A has the column's place in its word.
    HasShadowPixel:
    and #3
    asl a
    tax
    lda FIRMWARE_BANK + LeftMasks,x
    sta RightMask
    eor #$FFFF
    sta RightOutside
    lda CornerRow0,s
    and RightMask
    sta CornerRow0,s
    lda CornerRow1,s
    and RightMask
    sta CornerRow1,s
    lda CornerRow2,s
    and RightMask
    sta CornerRow2,s
    lda CornerRow3,s
    and RightMask
    sta CornerRow3,s
    ldy Pixels
    lda a:0,y
    and RightOutside
    ora CornerRow0,s
    sta a:0,y
    lda a:SCREEN_LINE_BYTES,y
    and RightOutside
    ora CornerRow1,s
    sta a:SCREEN_LINE_BYTES,y
    lda 2 * SCREEN_LINE_BYTES,y
    and RightOutside
    ora CornerRow2,s
    sta 2 * SCREEN_LINE_BYTES,y
    lda 3 * SCREEN_LINE_BYTES,y
    and RightOutside
    ora CornerRow3,s
    sta 3 * SCREEN_LINE_BYTES,y
    pla
    pla
    pla
    pla
    pla

    ;; Y is 0 if the block only got the screen's pixels.
    Finish:
    plb
    phy
    ldx #TOOL_SHOW_CURSOR
    jsl ToolDispatcher
    pla
    rts
.endproc

;; The pixels of a word from a column on, for each of the 8 columns of 2 bits.
LeftMasks:
    .word $FFFF, $FF3F, $FF0F, $FF03, $FF00, $3F00, $0F00, $0300

;; The pixels of a word up to a column, with it.
RightMasks:
    .word $00C0, $00F0, $00FC, $00FF, $C0FF, $F0FF, $FCFF, $FFFF

;; Puts the screen's pixels back from the block <SavedScreen>, which gets the menu's in their place.
.proc PutScreenBack
    ;; Pixels from the block.
    Pixels = $EA

    ;; Pixels from the screen.
    ScreenPixels = $EC

    ;; The address of the line on the screen.
    LinePlace = $EE

    ;; How many lines are left.
    LinesLeft = $F2

    ;; The bytes of a line less 2.
    LineBytes = $F4

    ;; The pointer to the block.
    SavedPointer = $F6

    ldx #TOOL_HIDE_CURSOR
    jsl ToolDispatcher
    ldy #HANDLE_BLOCK + 2
    lda [SavedScreen],y
    sta SavedPointer + 2
    lda [SavedScreen]
    sta SavedPointer
    ldy #SAVED_ADDRESS
    lda [SavedPointer],y
    sta LinePlace
    ldy #SAVED_BYTES
    lda [SavedPointer],y
    sta LineBytes
    ldy #SAVED_LINES
    lda [SavedPointer],y
    sta LinesLeft
    phb
    ldy #GLOBALS_PORT_PIXELS + 2
    lda [MenuBlock],y
    xba
    pha
    plb
    plb
    ldy #SAVED_PIXELS

    ;; Exchanges a line.
    SwapLine:
    ldx LineBytes

    ;; Exchanges a word.
    SwapWord:
    lda [SavedPointer],y
    sta Pixels
    phy
    txy
    lda (LinePlace),y
    sta ScreenPixels
    lda Pixels
    sta (LinePlace),y
    ply
    lda ScreenPixels
    sta [SavedPointer],y
    iny
    iny
    dex
    dex
    bpl SwapWord
    lda LinePlace
    clc
    adc #SCREEN_LINE_BYTES
    sta LinePlace
    dec LinesLeft
    bne SwapLine
    plb
    lda #1
    sta [SavedPointer]
    ldx #TOOL_SHOW_CURSOR
    jsl ToolDispatcher
    rts
.endproc

;; Makes a cache for a menu. The Memory Manager may take it until <ShowMenuImage> says otherwise.
.proc NewMenuCache
    jsr NewSavedBlock
    bcs Exit
    phx
    pha
    ldy #MENU_CACHE
    pla
    tax
    sta [MenuPointer],y
    iny
    iny
    pla
    sta [MenuPointer],y
    pea CACHE_PURGE_LEVEL
    pha
    phx
    jsr ForgetMenuImage
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Makes a block for the pixels that the menu covers.
;; Out: A = the low word of its handle, X = the high word, carry = set if there is no room
.proc NewSavedBlock
    ;; The bytes of a line.
    LineBytes = $EA

    ;; The number of lines.
    SavedLines = $EC

    ldy #MENU_WIDTH
    lda [MenuPointer],y
    clc
    ldx Is640Columns
    bne Is640
    adc #2
    bra HasPixels

    ;; The screen has 640 columns.
    Is640:
    adc #4
    lsr a

    ;; A has the width in units of half a byte.
    HasPixels:
    lsr a
    clc
    adc #4
    sta LineBytes
    and #1
    beq HasBytes
    inc LineBytes

    ;; The number of bytes is even.
    HasBytes:
    pha
    pha
    pei (LineBytes)
    ldy #MENU_HEIGHT
    lda [MenuPointer],y
    inc a
    sta SavedLines
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    plx
    clc
    adc #SAVED_PIXELS
    ldy MenuUser
    brl NewFixedBlock
.endproc

;; Has the menu be drawn anew the next time: the pixels in its cache aren't used any more.
.proc ForgetMenuImage
    ;; The handle of the cache, and the pointer to it.
    CachePointer = $EA

    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_CACHED
    beq Exit
    ldy #MENU_CACHE + 1
    lda [MenuPointer],y
    beq Exit
    iny
    lda [MenuPointer],y
    tax
    dey
    dey
    lda [MenuPointer],y
    sta CachePointer
    stx CachePointer + 2
    ldy #HANDLE_BLOCK + 2
    lda [CachePointer],y
    tay
    lda [CachePointer]
    sta CachePointer
    sty CachePointer + 2
    lda #0
    sta [CachePointer]

    ;; Returns.
    Exit:
    rts
.endproc

;; Does that for all menus in the bar.
.proc ForgetAllImages
    jsr FindFirstMenu
    beq Exit

    ;; The next menu.
    NextOne:
    jsr ForgetMenuImage
    jsr NextMenu
    bne NextOne

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the menu have no cache any more.
;;
;; A bug of Apple's has the block stay: bits 8 to 15 of the handle are 0 already as its low word is read, so that
;; <TOOL_DISPOSE_HANDLE> gets a wrong handle.
.proc DisposeMenuCache
    ldy #MENU_FLAGS
    lda [MenuPointer],y
    and #MENU_FLAG_CACHED
    beq Exit
    ldy #MENU_CACHE + 1
    lda [MenuPointer],y
    beq Exit
    iny
    lda [MenuPointer],y
    pha
    dey
    lda #0
    sta [MenuPointer],y
    dey
    lda [MenuPointer],y
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Has all menus in the bar have no cache any more.
.proc DisposeAllCaches
    jsr FindFirstMenu
    beq Exit

    ;; The next menu.
    NextOne:
    jsr DisposeMenuCache
    jsr NextMenu
    bne NextOne

    ;; Returns.
    Exit:
    rts
.endproc

;; Has the text have the style of an item.
.proc SetItemStyle
    ;; The style.
    TextStyle = $01

    ldy #ITEM_FLAGS
    lda [ItemPointer],y
    tax
    and #ITEM_FLAG_STYLE
    pha
    txa
    and #ITEM_FLAG_MORE_STYLE
    xba
    ora TextStyle,s
    sta TextStyle,s

    ;; The stack has the style.
    SetStyle:
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    rts
.endproc

;; Has the text have no style.
.proc SetPlainStyle
    pea 0
    bra SetItemStyle::SetStyle
.endproc

;; Keeps the pen, the text's font, style and mode, the colors and what is next to them in the port, on the stack under
;; the return address.
.proc KeepPortPart
    ;; The pointer to the port.
    PortPointer = $01

    ;; The port's words.
    KeptPart = $05

    ply
    tdc
    tax
    tsc
    sec
    sbc #PORT_KEPT_BYTES + 4
    tcs
    tcd
    phy
    phx
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pla
    sta PortPointer
    pla
    sta PortPointer + 2
    ldy #PORT_KEPT_FIRST + PORT_KEPT_BYTES - 2
    ldx #PORT_KEPT_BYTES - 2

    ;; Keeps a word.
    KeepWord:
    lda [PortPointer],y
    sta KeptPart,x
    dey
    dey
    dex
    dex
    bpl KeepWord
    pld
    rts
.endproc

;; Stores what <KeepPortPart> has kept in its port, and takes it from the stack.
.proc RestorePortPart
    ;; The pointer to the port.
    PortPointer = $05

    ;; The port's words.
    KeptPart = $09

    phd
    tsc
    tcd
    ldy #PORT_KEPT_FIRST + PORT_KEPT_BYTES - 2
    ldx #PORT_KEPT_BYTES - 2

    ;; Stores a word.
    RestoreWord:
    lda KeptPart,x
    sta [PortPointer],y
    dey
    dey
    dex
    dex
    bpl RestoreWord
    pld
    ply
    tsc
    clc
    adc #PORT_KEPT_BYTES + 4
    tcs
    phy
    rts
.endproc
