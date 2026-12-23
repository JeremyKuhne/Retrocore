; retrocore: style=strict
;; Makes a font of another size. It takes the port's font, scales the widths and the places of its characters with a
;; table, and draws each character's image line by line.

;; Makes a font of another size from the port's font. Pixels that fall together become one that is set if any of them
;; was.
;; In: X = the size of the port's font, Y = the size of the new one, A = the program's user ID
;; Out: A = the low word of the new font's handle, X = its high word, or carry = set for an error in A
.proc ScaleFont
    phd
    jsl FIRMWARE_BANK + StartScaling
    jsl FIRMWARE_BANK + LockSource
    jsl FIRMWARE_BANK + MakeWorkBlocks
    bcc MakeTableOfValues
    sta Value
    brl Fail

    ;; The font's lore is there: makes the table of scaled values.
    MakeTableOfValues:
    jsl FIRMWARE_BANK + MakeTable
    jsl FIRMWARE_BANK + MakeRows
    bcc Measure
    sta Value
    bra DisposeTable

    ;; The table is there.
    Measure:
    jsl FIRMWARE_BANK + MakeScaledFont
    bcc SetPointers
    sta Value
    bra DisposeLines

    ;; The new font's block is there.
    SetPointers:
    jsl FIRMWARE_BANK + SetScaledPointers
    bcc StoreHead
    sta Value
    bra DisposeFont

    ;; The pointers into it are right.
    StoreHead:
    jsl FIRMWARE_BANK + StoreHeads
    bcc Draw
    sta Value
    brl DisposeFont

    ;; The new font's record is there: draws the characters.
    Draw:
    jsl FIRMWARE_BANK + ClearImage
    jsl FIRMWARE_BANK + MakeCharacters
    lda LoreHandle + 2
    pha
    lda LoreHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    lda TableHandle + 2
    pha
    lda TableHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    jsl FIRMWARE_BANK + DisposeRows
    ldy #HANDLE_ATTRIBUTES
    lda [SourceHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [SourceHandle],y
    ldx ScaledHandle + 2
    lda ScaledHandle
    clc
    pld
    rtl

    ;; Ends with an error, and disposes of the new font.
    DisposeFont:
    lda ScaledHandle + 2
    pha
    lda ScaledHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Disposes of the room for the lines.
    DisposeLines:
    lda RowsHandle + 2
    pha
    lda RowsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Disposes of the table and of the font's lore.
    DisposeTable:
    lda LoreHandle + 2
    pha
    lda LoreHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    lda TableHandle + 2
    pha
    lda TableHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Ends with the error.
    Fail:
    ldy #HANDLE_ATTRIBUTES
    lda [SourceHandle],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [SourceHandle],y
    lda Value
    sec
    pld
    rtl
.endproc

;; Loads the port's font: its handle and the pointer to it.
;;
;; With bit 15 of its high word, what the port has is the handle of a block with the font's own handle 10 bytes from
;; its start. The documents don't have this.
.proc GetSourceFont
    ldy #PORT_FONT + 2
    lda [QuickDrawPort],y
    bpl Plain
    sta SourceHandle + 2

    ; The high word's bit 15 is set.
    ldy #PORT_FONT
    lda [QuickDrawPort],y
    sta SourceHandle
    lda [SourceHandle]
    sta SourceFont
    ldy #2
    lda [SourceHandle],y
    sta SourceFont + 2
    ldy #10
    lda [SourceFont],y
    sta SourceHandle
    ldy #12
    lda [SourceFont],y
    sta SourceHandle + 2
    bra Deref

    ;; The port has the font's handle.
    Plain:
    sta SourceHandle + 2
    dey
    dey
    lda [QuickDrawPort],y
    sta SourceHandle

    ;; Loads the pointer.
    Deref:
    lda [SourceHandle]
    sta SourceFont
    ldy #2
    lda [SourceHandle],y
    sta SourceFont + 2
    rtl
.endproc

;; Locks the port's font, and loads the pointers to its Macintosh's part and its image, and the characters it has.
.proc LockSource
    jsl FIRMWARE_BANK + GetSourceFont
    ldy #HANDLE_ATTRIBUTES
    lda [SourceHandle],y
    ora #ATTRIBUTE_LOCKED
    sta [SourceHandle],y
    lda [SourceFont]
    asl a
    clc
    adc SourceFont
    sta SourceData
    lda SourceFont + 2
    bcc HasData
    inc a

    ;; The pointer to the Macintosh's part is right.
    HasData:
    sta SourceData + 2
    ldy #FONT_FIRST
    lda [SourceData],y
    sta FirstCharacter
    ldy #FONT_LAST
    lda [SourceData],y
    sta LastCharacter
    inc a
    inc a
    inc a
    sec
    sbc FirstCharacter
    asl a
    sta CharacterBytes
    lda SourceData
    clc
    adc #FONT_IMAGE
    sta SourceImage
    lda SourceData + 2
    bcc HasImage
    inc a

    ;; The pointer to the image is right.
    HasImage:
    sta SourceImage + 2
    ldy #FONT_ROW_WORDS
    lda [SourceData],y
    asl a
    sta SourceRowBytes
    rtl
.endproc

;; Reads the font's lore, loads the pointers to its tables, and makes the block for the table of scaled values.
;; Out: carry = set for an error in A
.proc MakeWorkBlocks
    pha
    pha
    pea 0
    pea SCALED_HEAD_BYTES
    pei (ScaleUser)
    pea ATTRIBUTE_LOCKED
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc ReadLore
    plx
    plx
    rtl

    ;; The block for the lore is there.
    ReadLore:
    pla
    sta LoreHandle
    pla
    sta LoreHandle + 2
    lda [LoreHandle]
    sta FontLore
    ldy #2
    lda [LoreHandle],y
    sta FontLore + 2
    pea 0
    lda FontLore + 2
    pha
    lda FontLore
    pha
    pea SCALED_HEAD_BYTES
    ldx #TOOL_GET_FONT_LORE
    jsl ToolDispatcher
    pla
    cmp #SCALED_HEAD_BYTES
    bcc NoHighWord
    ldy #LORE_HIGH_WIDTHS
    lda [FontLore],y
    asl a
    sta WidthsBank
    bra FindTables

    ;; The font's lore has no high word for the tables.
    NoHighWord:
    stz WidthsBank

    ;; Finds the characters' offsets and widths, and their places in the image before these.
    FindTables:
    ldy #FONT_WIDTHS
    lda [SourceData],y
    asl a
    sta WidthsOffset
    clc
    adc #FONT_WIDTHS
    adc SourceData
    sta SourceWidths
    lda SourceData + 2
    adc WidthsBank
    sta SourceWidths + 2
    lda SourceWidths
    sec
    sbc CharacterBytes
    sta SourcePlaces
    lda SourceWidths + 2
    bcs HasPlaces
    dec a

    ;; The pointer to the places is right.
    HasPlaces:
    sta SourcePlaces + 2
    ldy #LORE_REACH
    lda [FontLore],y
    ldy #FONT_ASCENT
    cmp [SourceData],y
    bpl CheckDescent
    lda [SourceData],y

    ;; The table goes up to the largest of the values to scale: the characters' reach, the lines above and below the
    ;; base line, the leading, and the width of the font's rectangle.
    CheckDescent:
    ldy #FONT_DESCENT
    cmp [SourceData],y
    bpl CheckLeading
    lda [SourceData],y

    ;; Is the leading larger?
    CheckLeading:
    ldy #FONT_LEADING
    cmp [SourceData],y
    bpl CheckBox
    lda [SourceData],y

    ;; Is the rectangle's width larger?
    CheckBox:
    ldy #FONT_BOX_WIDTH
    cmp [SourceData],y
    bpl MakeBlock
    lda [SourceData],y

    ;; Makes the block for two values more.
    MakeBlock:
    sta LargestValue
    pha
    pha
    pea 0
    lda LargestValue
    inc a
    inc a
    asl a
    sta LastValue
    inc a
    inc a
    pha
    pei (ScaleUser)
    pea ATTRIBUTE_LOCKED
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HasBlock
    sta Value
    plx
    plx
    lda LoreHandle + 2
    pha
    lda LoreHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    lda Value
    sec
    rtl

    ;; The block is there.
    HasBlock:
    pla
    sta TableHandle
    pla
    sta TableHandle + 2
    lda [TableHandle]
    sta TablePointer
    ldy #2
    lda [TableHandle],y
    sta TablePointer + 2
    clc
    rtl
.endproc

;; Measures the new font, and makes its block.
;; Out: carry = set for an error in A
.proc MakeScaledFont
    ldy #FONT_ASCENT
    lda [SourceData],y
    jsl FIRMWARE_BANK + Scale
    sta ScaledAscent
    ldy #FONT_DESCENT
    lda [SourceData],y
    jsl FIRMWARE_BANK + Scale
    sta ScaledDescent
    clc
    adc ScaledAscent
    sta ScaledHeight
    ldy #FONT_BOX_HEIGHT
    lda [SourceData],y
    sta SourceHeight
    ldy CharacterBytes
    dey
    dey
    lda [SourcePlaces],y
    pha
    pha
    pha
    pei (NewSize)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    sta Value
    pla
    sta Value + 2
    lda OldSize
    dec a
    clc
    adc Value
    sta Value
    bcc Divide
    inc Value + 2

    ;; The width of the image is that of the old one times the new size, divided by the old size and rounded up.
    Divide:
    pha
    pha
    pha
    pha
    lda Value + 2
    pha
    lda Value
    pha
    pea 0
    pei (OldSize)
    ldx #TOOL_LONG_DIVIDE
    jsl ToolDispatcher
    pla
    sta Value
    plx
    beq AddPixels
    plx
    plx
    brl TooLarge

    ;; The width fits in 16 bits.
    AddPixels:
    plx
    plx

    ; Each character may take a pixel more.
    lda CharacterBytes
    lsr a
    clc
    adc Value
    bcc SetRowBytes
    brl TooLarge

    ;; The line has whole words.
    SetRowBytes:
    clc
    adc #15
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta ScaledRowBytes
    pea 0
    pea 0
    pei (ScaledRowBytes)
    pei (ScaledHeight)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    sta ImageBytes
    pla
    sta ImageBytes + 2
    lda #SCALED_HEAD_BYTES + FONT_IMAGE
    clc
    adc CharacterBytes
    adc CharacterBytes
    adc ImageBytes
    sta Value
    lda ImageBytes + 2
    bcc MakeBlock
    inc a

    ;; Makes a block for the record, the image and the two tables.
    MakeBlock:
    sta Value + 2
    pea 0
    pea 0
    pei (Value + 2)
    pei (Value)
    pei (ScaleUser)
    pea ATTRIBUTE_LOCKED
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HasBlock
    plx
    plx
    rtl

    ;; The image would be wider than 65,535 pixels.
    TooLarge:
    lda #ERROR_TOO_LARGE
    sec
    rtl

    ;; The block is there.
    HasBlock:
    pla
    sta ScaledHandle
    pla
    sta ScaledHandle + 2
    clc
    rtl
.endproc

;; Loads the pointers into the new font: to its Macintosh's part, its image, its characters' places, and their offsets
;; and widths.
;; Out: carry = set for an error in A
.proc SetScaledPointers
    lda [ScaledHandle]
    sta ScaledFont
    ldy #2
    lda [ScaledHandle],y
    sta ScaledFont + 2
    lda ScaledFont
    clc
    adc #SCALED_HEAD_BYTES
    sta ScaledData
    lda ScaledFont + 2
    bcc HasData
    inc a
    clc

    ;; The pointer to the Macintosh's part is right.
    HasData:
    sta ScaledData + 2
    lda ScaledData
    adc #FONT_IMAGE
    sta ScaledImage
    lda ScaledData + 2
    bcc HasImage
    inc a

    ;; The pointer to the image is right.
    HasImage:
    sta ScaledImage + 2
    lda ScaledImage
    clc
    adc ImageBytes
    sta ScaledPlaces
    lda ScaledImage + 2
    adc ImageBytes + 2
    bcc HasPlaces
    lda #ERROR_TOO_LARGE
    rtl

    ;; The pointer to the places is right.
    HasPlaces:
    sta ScaledPlaces + 2
    lda ScaledPlaces
    clc
    adc CharacterBytes
    sta ScaledWidths
    lda ScaledPlaces + 2
    bcc HasWidths
    inc a
    clc

    ;; The pointer to the offsets and widths is right.
    HasWidths:
    sta ScaledWidths + 2
    rtl
.endproc

;; Stores the records at the start of the new font.
;; Out: carry = clear
.proc StoreHeads
    lda #SCALED_HEAD_BYTES / 2
    sta [ScaledFont]
    ldy #LORE_FAMILY
    lda [FontLore],y
    ldy #FONT_FAMILY
    sta [ScaledFont],y
    ldy #LORE_STYLE
    lda [FontLore],y
    ldy #FONT_STYLE
    sta [ScaledFont],y
    lda NewSize
    ldy #FONT_SIZE
    sta [ScaledFont],y
    lda #SCALED_VERSION
    ldy #FONT_VERSION
    sta [ScaledFont],y
    ldy #LORE_REACH
    lda [FontLore],y
    jsl FIRMWARE_BANK + Scale
    ldy #FONT_REACH
    sta [ScaledFont],y
    ldy #FONT_TYPE
    lda [SourceData],y
    sta [ScaledData],y
    ldy #FONT_FIRST
    lda [SourceData],y
    sta [ScaledData],y
    ldy #FONT_LAST
    lda [SourceData],y
    sta [ScaledData],y
    ldy #FONT_WIDEST
    lda [SourceData],y
    jsl FIRMWARE_BANK + Scale
    ldy #FONT_WIDEST
    sta [ScaledData],y
    ldy #FONT_KERN
    lda [SourceData],y

    ; These values are negative.
    eor #$FFFF
    inc a
    jsl FIRMWARE_BANK + Scale
    eor #$FFFF
    inc a
    ldy #FONT_KERN
    sta [ScaledData],y
    ldy #FONT_BOX_WIDTH
    lda [SourceData],y
    jsl FIRMWARE_BANK + Scale
    ldy #FONT_BOX_WIDTH
    sta [ScaledData],y
    lda ScaledHeight
    ldy #FONT_BOX_HEIGHT
    sta [ScaledData],y
    lda ScaledData
    clc
    adc #FONT_WIDTHS
    sta Value
    lda ScaledData + 2
    bcc SetTables
    inc a

    ;; Stores the words from <FONT_WIDTHS> to the offsets and widths.
    SetTables:
    sta Value + 2
    lda ScaledWidths
    sec
    sbc Value
    sta Value
    lda ScaledWidths + 2
    sbc Value + 2
    sta Value + 2
    lsr a
    ldy #FONT_HIGH_WIDTHS
    sta [ScaledFont],y
    lda Value
    ror a
    ldy #FONT_WIDTHS
    sta [ScaledData],y
    lda ScaledAscent
    ldy #FONT_ASCENT
    sta [ScaledData],y
    lda ScaledDescent
    ldy #FONT_DESCENT
    sta [ScaledData],y
    eor #$FFFF
    inc a
    ldy #FONT_NEGATIVE_DESCENT
    sta [ScaledData],y
    ldy #FONT_LEADING
    lda [SourceData],y
    jsl FIRMWARE_BANK + Scale
    ldy #FONT_LEADING
    sta [ScaledData],y
    lda ScaledRowBytes
    lsr a
    ldy #FONT_ROW_WORDS
    sta [ScaledData],y
    clc
    rtl
.endproc

;; Clears the new font's image.
.proc ClearImage
    lda ScaledImage
    sta Value
    lda ScaledImage + 2
    sta Value + 2
    lda #0
    ldx ImageBytes + 2
    beq LastBank

    ;; Clears the next 64 KB.
    NextBank:
    ldy #$FFFE

    ;; Clears a word.
    ClearWord:
    sta [Value],y
    dey
    dey
    bne ClearWord
    sta [Value]
    inc Value + 2
    dex
    bne NextBank

    ;; The bytes that are left. For none, this clears 64 KB after the image, a bug of Apple's.
    LastBank:
    ldy ImageBytes
    bra CountWord

    ;; Clears a word.
    StoreWord:
    sta [Value],y

    ;; Goes on with the word before it.
    CountWord:
    dey
    dey
    bne StoreWord
    sta [Value]
    rtl
.endproc

;; Stores the new characters' places, offsets and widths, and draws their images.
.proc MakeCharacters
    lda CharacterBytes
    dec a
    dec a
    sta LastPlace
    lda #0
    sta Character
    sta ScaledPlace
    sta [ScaledPlaces]

    ;; The next character: does the font have it?
    Next:
    ldy Character
    lda [SourceWidths],y
    cmp #NO_CHARACTER
    bne ScaleWidths
    sta [ScaledWidths],y
    lda ScaledPlace
    iny
    iny
    sta [ScaledPlaces],y
    cpy LastPlace
    beq End
    sty Character
    bra Next

    ;; Scales its offset and its width, which are a byte each.
    ScaleWidths:
    sta Value
    and #$FF
    jsl FIRMWARE_BANK + Scale
    sta Value + 2
    lda Value
    xba
    and #$FF
    jsl FIRMWARE_BANK + Scale
    xba
    ora Value + 2
    ldy Character
    sta [ScaledWidths],y
    lda [SourcePlaces],y
    sta Value
    iny
    iny

    ; The image is as wide as the difference to the next character's place.
    sty Character
    lda [SourcePlaces],y
    sec
    sbc Value
    beq StorePlace
    sta SourceWidth
    jsl FIRMWARE_BANK + Scale
    sta ScaledWidth
    jsl FIRMWARE_BANK + ScaleCharacter
    lda ScaledPlace
    clc
    adc ScaledWidth
    sta ScaledPlace

    ;; Stores the place of the next character.
    StorePlace:
    lda ScaledPlace
    ldy Character
    sta [ScaledPlaces],y
    cpy LastPlace
    beq End
    bra Next

    ;; The table of offsets and widths ends with an entry of $FFFF.
    End:
    lda #NO_CHARACTER
    sta [ScaledWidths],y
    rtl
.endproc

;; Makes the table of the scaled values, each rounded up: the new size's part of the old size is added again and
;; again.
.proc MakeTable
    pea 0
    pea 0
    pei (NewSize)
    pei (OldSize)
    ldx #TOOL_U_DIVIDE
    jsl ToolDispatcher
    pla
    sta WholePart
    pla
    sta Remainder
    lda OldSize
    dec a
    sta Rest
    lda #0
    sta [TablePointer]
    sta ScaledValue
    ldy #2

    ;; Adds the whole part and the rest.
    Next:
    lda Rest
    clc
    adc Remainder
    cmp OldSize
    bmi Store
    inc ScaledValue
    sec
    sbc OldSize

    ;; Stores the value.
    Store:
    sta Rest
    lda ScaledValue
    clc
    adc WholePart
    sta ScaledValue
    sta [TablePointer],y
    cpy LastValue
    beq Exit
    iny
    iny
    bra Next

    ;; The table is full.
    Exit:
    rtl
.endproc

;; Scales a value.
;; In: A = the value, which is <LargestValue> at most
;; Out: A = the scaled value
.proc Scale
    asl a
    tay
    lda [TablePointer],y
    rtl
.endproc

;; Has the direct page be the third of QuickDraw II's, and stores the pointer to the port, the sizes and the user ID
;; there.
;; In: X = the old size, Y = the new size, A = the user ID
.proc StartScaling
    ;; The pointer to the port, in QuickDraw II's first direct page.
    Port = $24

    phx
    phy
    pha
    pha
    pha
    pea 0
    pea 4
    ldx #TOOL_GET_WAP
    jsl ToolDispatcher
    pla
    plx
    tcd
    lda Port
    pha
    lda Port + 2
    pha
    tdc
    clc
    adc #$0200
    tcd
    pla
    sta QuickDrawPort + 2
    pla
    sta QuickDrawPort
    pla
    sta ScaleUser
    pla
    sta NewSize
    pla
    sta OldSize
    rtl
.endproc

;; Makes the room for a line of a character, before and after it is scaled. It doesn't check for an error of
;; <TOOL_NEW_HANDLE>.
;; Out: carry = set when the second line starts in the next bank, which <ScaleFont> takes for an error, a bug of
;;   Apple's
.proc MakeRows
    lda LargestValue
    inc a
    inc a
    sta SourceRowRoom
    lda LargestValue
    jsl FIRMWARE_BANK + Scale
    inc a
    inc a
    sta ScaledRowRoom
    lda SourceRowRoom
    clc
    adc ScaledRowRoom
    asl a
    asl a
    pha
    pha
    pha
    pea 0
    pha
    lda ScaleUser
    pha
    pea ATTRIBUTE_LOCKED
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    plx
    sta RowsHandle
    stx RowsHandle + 2
    lda [RowsHandle]
    sta SourceRow
    ldy #2
    lda [RowsHandle],y
    sta SourceRow + 2
    ply
    dey
    dey
    lda #0

    ;; Clears a word.
    ClearWord:
    sta [SourceRow],y
    dey
    dey
    bpl ClearWord
    lda SourceRowRoom
    asl a
    clc
    adc SourceRow
    sta ScaledRow
    lda SourceRow + 2
    bcc HasRows
    inc a

    ;; The pointer to the second line is right.
    HasRows:
    sta ScaledRow + 2
    rtl
.endproc

;; Draws a character of the new font.
;; In: Value = its place in the old image, SourceWidth = its width there, ScaledPlace = its new place, ScaledWidth =
;;   its new width
.proc ScaleCharacter
    lda ScaledWidth
    bne Start
    rtl

    ;; It has a width.
    Start:
    phb
    jsl FIRMWARE_BANK + PrepareCharacter
    stz Line
    lda Value
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta SourceWordBytes
    clc
    adc SourceImage
    sta SourceLine
    lda SourceImage + 2
    bcc HasSource
    inc a

    ;; The pointer to its first line is right.
    HasSource:
    sta SourceLine + 2
    lda Value
    clc
    adc SourceWidth
    dec a
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sec
    sbc SourceWordBytes
    sta LastWord
    inc a
    inc a
    sta SourceWordBytes
    lda ScaledPlace
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta ScaledWordBytes
    clc
    adc ScaledImage
    sta ScaledLine
    lda ScaledImage + 2
    bcc HasScaled
    inc a

    ;; The pointer to the new character's first line is right.
    HasScaled:
    sta ScaledLine + 2
    lda ScaledPlace
    clc
    adc ScaledWidth
    dec a
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sec
    sbc ScaledWordBytes
    sta ScaledLastWord
    inc a
    inc a
    sta ScaledWordBytes
    pei (ScaledLine + 1)
    plb
    plb
    bra ReadLine

    ;; Goes on with the next line of the old image.
    NextSource:
    lda SourceLine
    clc
    adc SourceRowBytes
    sta SourceLine
    bcc ReadLine
    inc SourceLine + 2

    ;; Copies the line.
    ReadLine:
    ldy SourceWordBytes
    dey
    dey

    ;; Copies a word of it.
    CopyWord:
    lda [SourceLine],y
    sta [SourceRow],y
    dey
    dey
    bpl CopyWord
    lda RowRest
    clc
    adc ScaledHeight
    sta RowRest
    dec a
    bpl MakeLine
    jsl FIRMWARE_BANK + AddLines

    ;; Takes only the character's own pixels, and scales the line.
    MakeLine:
    lda [SourceRow]
    and FirstMask
    sta [SourceRow]
    ldy LastWord
    lda [SourceRow],y
    and LastMask
    sta [SourceRow],y
    jsl FIRMWARE_BANK + ScaleRow
    ldy ScaledLastWord
    lda [ScaledRow],y
    and ScaledLastMask
    sta [ScaledRow],y

    ;; Adds it to the new image.
    DrawLine:
    ldy ScaledWordBytes
    dey
    dey

    ;; Adds a word.
    DrawWord:
    lda [ScaledLine],y
    ora [ScaledRow],y
    sta [ScaledLine],y
    dey
    dey
    bpl DrawWord
    lda ScaledLine
    clc
    adc ScaledRowBytes
    sta ScaledLine
    bcc CountLine
    inc ScaledLine + 2

    ;; One more line. The same line of the old image may be there again.
    CountLine:
    lda Line
    inc a
    cmp ScaledHeight
    bpl Exit
    sta Line
    lda RowRest
    sec
    sbc SourceHeight
    sta RowRest
    bpl DrawLine
    bra NextSource

    ;; The character is done.
    Exit:
    plb
    rtl
.endproc

;; Disposes of the room for the lines.
.proc DisposeRows
    lda RowsHandle + 2
    pha
    lda RowsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    rtl
.endproc

;; Makes the masks of a character's first and last words, and finds how its width changes.
.proc PrepareCharacter
    lda SourceHeight
    lsr a
    eor #$FFFF
    inc a
    sta RowRest
    lda Value
    and #$0F
    asl a
    tax
    lda FIRMWARE_BANK + FirstMasks,x
    sta FirstMask
    lda Value
    clc
    adc SourceWidth
    and #$0F
    asl a
    tax
    lda FIRMWARE_BANK + LastMasks,x
    sta LastMask
    lda ScaledPlace
    clc
    adc ScaledWidth
    and #$0F
    asl a
    tax
    lda FIRMWARE_BANK + LastMasks,x
    sta ScaledLastMask
    lda ScaledWidth
    cmp SourceWidth
    bne OtherWidth
    lda ScaledPlace
    and #$0F
    pha
    lda Value
    and #$0F
    cmp 1,s
    beq SameBits
    pla
    lda #SCALE_MOVED
    sta Kind
    clc
    rtl

    ;; The place in the word is the same too.
    SameBits:
    pla
    lda #SCALE_SAME
    sta Kind
    clc
    rtl

    ;; The width changes.
    OtherWidth:
    pha
    pha
    bmi Narrower
    lda #SCALE_WIDER
    sta Kind
    pei (SourceWidth)
    pei (ScaledWidth)
    bra GetRatio

    ;; The new character is narrower.
    Narrower:
    lda #SCALE_NARROWER
    sta Kind
    pei (ScaledWidth)
    pei (SourceWidth)

    ;; Divides the narrower width by the wider one.
    GetRatio:
    ldx #TOOL_FIX_RATIO
    jsl ToolDispatcher
    pla
    sta Ratio
    pla
    clc
    rtl
.endproc

;; Adds the pixels of the lines that fall together with this one.
.proc AddLines
    lda SourceLine
    clc
    adc SourceRowBytes
    sta SourceLine
    bcc Add
    inc SourceLine + 2

    ;; The pointer to the next line is right.
    Add:
    ldy SourceWordBytes
    dey
    dey

    ;; Adds a word of it.
    AddWord:
    lda [SourceLine],y
    ora [SourceRow],y
    sta [SourceRow],y
    dey
    dey
    bpl AddWord
    lda RowRest
    clc
    adc ScaledHeight
    sta RowRest
    dec a
    bmi AddLines
    rtl
.endproc

;; Makes the new character's line from the old one's.
.proc ScaleRow
    ldx Kind
    jmp (ScaleRows,x)
.endproc

;; The routines for a character of the same width and place, of the same width, of a greater width and of a smaller
;; one.
ScaleRows:
    .word CopyRow
    .word MoveRow
    .word WidenRow
    .word NarrowRow

;; Copies a line.
.proc CopyRow
    ldy SourceWordBytes
    dey
    dey

    ;; Copies a word.
    CopyWord:
    lda [SourceRow],y
    sta [ScaledRow],y
    dey
    dey
    bpl CopyWord
    rtl
.endproc

;; Copies a line with its pixels moved in the words.
.proc MoveRow
    stz CarriedBits
    ldy #0
    lda Value
    and #$0F
    pha
    lda ScaledPlace
    and #$0F
    cmp 1,s
    bcs GoRight

    ; The pixels go left: each word gets its first pixels from what the shift of the word before it moves out.
    clc
    adc #16
    sec
    sbc 1,s
    asl a
    sta ShiftDistance
    pla

    ;; The next word of the old line.
    MoveLeft:
    lda [SourceRow],y
    sta Bits
    ldx ShiftDistance
    jsl ShiftCarryByVector
    sta NextBits
    lda Bits
    ldx ShiftDistance
    jsl ShiftWordByVector
    ora CarriedBits
    dey
    dey
    bmi KeepBits
    sta [ScaledRow],y

    ;; Keeps the rest for the next word.
    KeepBits:
    lda NextBits
    sta CarriedBits
    iny
    iny
    cpy ScaledWordBytes
    bpl Exit
    iny
    iny
    bra MoveLeft

    ;; The pixels go right.
    GoRight:
    sec
    sbc 1,s
    asl a
    sta ShiftDistance
    pla

    ;; The next word of the old line.
    MoveRight:
    lda [SourceRow],y
    sta Bits
    ldx ShiftDistance
    jsl ShiftCarryByVector
    sta NextBits
    lda Bits
    ldx ShiftDistance
    jsl ShiftWordByVector
    ora CarriedBits
    sta [ScaledRow],y
    lda NextBits
    sta CarriedBits
    iny
    iny
    cpy ScaledWordBytes
    bmi MoveRight

    ;; Returns.
    Exit:
    rtl
.endproc

;; Makes a line that is narrower: one pixel from one or more.
.proc NarrowRow
    lda ScaledPlace
    and #$0F
    eor #$0F
    inc a
    sta PixelsToStore
    stz ScaledBits
    lda Value
    and #$0F
    tax
    eor #$0F
    inc a
    sta PixelsLeft
    lda [SourceRow]
    xba
    cpx #0
    beq Start

    ;; Moves the character's first pixel to bit 15.
    SkipPixel:
    asl a
    dex
    bne SkipPixel

    ;; The first word is ready.
    Start:
    sta SourceBits
    ldy #2
    sty SourcePlace
    stz StorePlace
    stz PixelRest

    ;; Counts the pixels that become the next one.
    NextPixel:
    lda PixelRest
    ldx #0

    ;; One more, until the sum of the ratios is over 65,535.
    CountPixel:
    inx
    clc
    adc Ratio
    bcc CountPixel
    sta PixelRest
    stz PixelsSet

    ;; Takes a pixel.
    TakePixel:
    asl SourceBits
    bcc CountBit
    inc PixelsSet

    ;; Is the word used up?
    CountBit:
    dec PixelsLeft
    bne HasPixel
    lda #16
    sta PixelsLeft
    ldy SourcePlace
    lda [SourceRow],y
    cpy SourceWordBytes
    bmi StoreWord
    lda #0

    ;; Takes the next word.
    StoreWord:
    iny
    iny
    sty SourcePlace
    xba
    sta SourceBits

    ;; Are there more pixels for this one?
    HasPixel:
    dex
    bne TakePixel

    ; The new pixel is set if one of them was.
    lda PixelsSet
    cmp #1
    rol ScaledBits
    dec PixelsToStore
    bne NextPixel
    lda ScaledBits
    xba
    ldy StorePlace
    sta [ScaledRow],y
    iny
    iny
    sty StorePlace
    cpy ScaledWordBytes
    bpl Exit
    stz ScaledBits
    lda #16
    sta PixelsToStore
    bra NextPixel

    ;; The line is full.
    Exit:
    rtl
.endproc

;; Makes a line that is wider: one or more pixels from one.
.proc WidenRow
    lda ScaledPlace
    and #$0F
    eor #$0F
    inc a
    sta PixelsToStore
    stz ScaledBits
    lda Value
    and #$0F
    tax
    eor #$0F
    inc a
    sta PixelsLeft
    lda [SourceRow]
    xba
    cpx #0
    beq Start

    ;; Moves the character's first pixel to bit 15.
    SkipPixel:
    asl a
    dex
    bne SkipPixel

    ;; The first word is ready.
    Start:
    sta SourceBits
    ldy #2
    sty SourcePlace
    stz StorePlace
    stz PixelRest
    php

    ;; Counts the pixels that the next one becomes.
    NextPixel:
    ldx #0
    lda PixelRest

    ;; One more, until the sum of the ratios is over 65,535.
    CountPixel:
    inx
    clc
    adc Ratio
    bcc CountPixel
    sta PixelRest
    plp
    asl SourceBits
    php
    dec PixelsLeft
    bne StorePixel
    lda #16
    sta PixelsLeft
    ldy SourcePlace
    lda [SourceRow],y
    iny
    iny
    sty SourcePlace
    xba
    sta SourceBits

    ;; Stores the pixel, which is in the carry.
    StorePixel:
    plp
    php
    rol ScaledBits
    dec PixelsToStore
    bne HasRoom
    lda ScaledBits
    xba
    ldy StorePlace
    sta [ScaledRow],y
    iny
    iny
    sty StorePlace
    cpy ScaledWordBytes
    bpl Exit
    stz ScaledBits
    lda #16
    sta PixelsToStore

    ;; Is the pixel needed again?
    HasRoom:
    dex
    bne StorePixel
    bra NextPixel

    ;; The line is full.
    Exit:
    plp
    rtl
.endproc

;; The pixels from a place in a word on, for the places 0 to 15, with the word's first byte first.
FirstMasks:
    .word $FFFF, $FF7F, $FF3F, $FF1F, $FF0F, $FF07, $FF03, $FF01
    .word $FF00, $7F00, $3F00, $1F00, $0F00, $0700, $0300, $0100

;; The pixels up to a place in a word, in the same way.
LastMasks:
    .word $FFFF, $0080, $00C0, $00E0, $00F0, $00F8, $00FC, $00FE
    .word $00FF, $80FF, $C0FF, $E0FF, $F0FF, $F8FF, $FCFF, $FEFF
