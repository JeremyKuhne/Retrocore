; retrocore: style=strict
;; The text buffer, in which text is made with a bit for each pixel before it goes to the image ($6DCE-$72F5).

;; Gets the text buffer, and finds its place so that the pen has the same place in a word, through
;; <StartTextBufferVector>.
.proc StartTextBuffer
    ldx TextBufferHandle + 2
    lda TextBufferHandle
.if ROM_VERSION = 0
    jsr LockHandle
.else
    jsr ReadHandle
.endif
    stx BufferData + 2
    sta BufferData
    lda TextBufferWords
    asl a
    sta BufferRowBytes
    lda PenLeft
    sec
    sbc BoundsLeft
    and #15
    sta Work

    ; The buffer has room for characters that reach to the left.
.if ROM_VERSION = 0
    FindReach
.else
    ldx #QUICKDRAW_PAGE_2
    lda <TextReach,x
.endif
    clc
    adc #32
    and #$FFF0
    ora Work
    sta TextStart
    sta TextPlace
    lda PenLeft
    sec
    sbc TextStart
    sta BufferLeft
    ldy #PORT_PEN_PLACE
    lda [Port],y
    sec
    sbc FontAscent
    dec a
    sta BufferTop
    lda #HIGHEST_COORDINATE
    sta InkLeft
    lda #LOWEST_COORDINATE
    sta InkRight
    rtl
.endproc

;; Makes the handle of the text buffer, through <NewTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
.proc NewTextBuffer
    pea 0
    pea 0

    ; The size is 15 bytes, until <SetTextBuffer> or <SizeTextBuffer> set it.
    pea 0
    pea 15
    lda QuickDrawOwner
    pha
    pea 0
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc HaveMemory
    plx
    plx
    rtl

    ;; Has the handle.
    HaveMemory:
    pla
    sta TextBufferHandle
    pla
    sta TextBufferHandle + 2
    lda #0
    rtl
.endproc

;; Clears the words from <InkLeft> to <InkRight> in the text buffer, through <ClearTextBufferVector>.
;; In: InkLeft = the first word, InkRight = the last word
.proc ClearTextBuffer
    phb
    lda InkLeft
    asl a
    sta Work
    clc
    adc BufferData
    sta BufferLine
    lda BufferData + 2
.if ROM_VERSION = 3
    bcc HaveBank
    inc a

    ;; Has the bank.
    HaveBank:
.else
    adc #0
.endif
    sta BufferLine + 2
    pei (BufferLine + 1)
    plb
    plb
    lda InkRight
    asl a
    sec
    sbc Work
    sta RowSpan
    lda FontHeight
    sta LinesLeft

    ;; Clears a line.
    NextLine:
    lda #0
    ldy #0

    ;; Clears a word.
    NextWord:
    sta (BufferLine),y
    cpy RowSpan
    beq LineDone
    iny
    iny
    bra NextWord

    ;; The next line.
    LineDone:
    dec LinesLeft
    beq Done
    lda BufferLine
    clc
    adc BufferRowBytes
    sta BufferLine
    bcc SameBank
    inc BufferLine + 2
    pei (BufferLine + 1)
    plb
    plb

    ;; Goes on.
    SameBank:
    bra NextLine

    ;; Has all lines.
    Done:
    plb
    rtl
.endproc

;; Clears what the last text has left in the text buffer, through <ClearUsedTextVector>.
.proc ClearUsedText
    lda InkRight
    cmp InkLeft
    bpl HasInk
    bra Done

    ;; There are pixels.
    HasInk:
    lsr a
    lsr a
    lsr a
    lsr a
    sta InkRight
    lda InkLeft
    lsr a
    lsr a
    lsr a
    lsr a
    sta InkLeft
    jsl ClearTextBufferVector

    ;; Returns.
    Done:
.if ROM_VERSION = 0
    lda TextBufferHandle
    ldx TextBufferHandle + 2
    jsr UnlockHandle
.endif
    rtl
.endproc

;; Makes the text bold and underlined, through <StyleTextVector>.
.proc StyleText
    stz BoundsOnly
    bra StyleBounds::CheckStyles
.endproc

;; Finds the bounds of bold and underlined text, through <StyleBoundsVector>.
.proc StyleBounds
    lda #$FFFF
    sta BoundsOnly

    ;; Is there a style?
    CheckStyles:
    lda Style
    beq Done
    bit #STYLE_BOLD
    beq CheckUnderline
    jsl EmboldenTextVector
    lda Style

    ;; Is it underlined?
    CheckUnderline:
    bit #STYLE_UNDERLINE
    beq Done
    jsl UnderlineTextVector

    ;; Returns.
    Done:
    rtl
.endproc

;; Makes the text bold: turns on the pixel right of each pixel, through <EmboldenTextVector>. A bug of Apple's in ROM
;; 00: in a line of more than one word, the pixel right of the last one is lost when it is in the next word.
.proc EmboldenText
    lda InkRight
    cmp InkLeft
    bpl HasInk
    rtl

    ;; The text becomes a pixel wider.
    HasInk:
.if ROM_VERSION = 0
    lda BoundsOnly
    beq HasImage
    brl MoveRight
.else
    inc InkRight
    lda BoundsOnly
    beq HasImage
    rtl
.endif

    ;; The first word, and the bytes to the last one.
    HasImage:
    phb
    lda FontHeight
    sta LinesLeft
    lda InkLeft
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta Work
    clc
    adc BufferData
    sta BufferLine
    lda BufferData + 2
.if ROM_VERSION = 3
    bcc HaveBank
    inc a

    ;; Has the bank.
    HaveBank:
.else
    adc #0
.endif
    sta BufferLine + 2
    pei (BufferLine + 1)
    plb
    plb
    lda InkRight
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sec
    sbc Work
    bne ManyWords
    brl OneWord

    ;; A line has more than one word.
    ManyWords:
    sta RowSpan

    ;; From the last word to the first.
    NextLine:
    ldy RowSpan
    lda (BufferLine),y
    xba
    lsr a
    sta Work

    ;; The word before gives its last bit.
    NextWord:
    tyx
    dey
    dey
    sty Work2 + 2
    lda (BufferLine),y
    xba
    lsr a
    sta Work2
    lda Work
    bcc NoCarry
    ora #$8000

    ;; Adds the shifted word.
    NoCarry:
    txy
    xba
    ora (BufferLine),y
    sta (BufferLine),y
    ldy Work2 + 2
    beq FirstWord
    lda Work2
    sta Work
    bra NextWord

    ;; The first word of the line.
    FirstWord:
    lda Work2
    xba
    ora (BufferLine)
    sta (BufferLine)
    dec LinesLeft
    beq Done
    lda BufferLine
    clc
    adc BufferRowBytes
    sta BufferLine
    bcc SameBank
    inc BufferLine + 2
    pei (BufferLine + 1)
    plb
    plb

    ;; Goes on.
    SameBank:
    bra NextLine

    ;; A line has one word.
    OneWord:
    lda (BufferLine)
    xba
    lsr a
    xba
    ora (BufferLine)
    sta (BufferLine)
.if ROM_VERSION = 0
    bcc OneWordDone

    ; The last pixel moved into the next word.
    lda #$0080
    ldy #2
    ora (BufferLine),y
    sta (BufferLine),y

    ;; The next line.
    OneWordDone:
.endif
    dec LinesLeft
    beq Done
    lda BufferLine
    clc
    adc BufferRowBytes
    sta BufferLine
    bcc SameBankToo
    inc BufferLine + 2
    pei (BufferLine + 1)
    plb
    plb

    ;; Goes on.
    SameBankToo:
    bra OneWord

    ;; Has all lines.
    Done:
    plb
.if ROM_VERSION = 0

    ;; The text became a pixel wider.
    MoveRight:
    inc InkRight
.endif
    rtl
.endproc

;; Underlines the text on the second line below the base line, through <UnderlineTextVector>. The line stays away from
;; the pixels that reach below it.
.proc UnderlineText
    ;; $FFFF when the font has a line below the underline, or 0.
    SecondLine = $2C

    ;; The bit that goes to the next word.
    CarryBit = $2E

    ;; The address of the line above the underline.
    BaseLine = $B6

    ;; The address of the line below the underline.
    LineBelow = $D2

    lda FontDescent
    cmp #2
    beq OneLine
    bpl TwoLines
    rtl

    ;; The font has no line below the underline.
    OneLine:
    lda #0
    bra HaveLines

    ;; It has.
    TwoLines:
    lda #$FFFF

    ;; The underline's left and right end.
    HaveLines:
    sta SecondLine
    lda InkRight
    cmp InkLeft
    bpl HasInk
    lda TextPlace
    cmp TextStart
.if ROM_VERSION = 0
    bpl NoInk
.else
    bne NoInk
.endif
    rtl

    ;; The text has no pixels, only spaces.
    NoInk:
    dec a
    sta InkRight
    lda TextStart
    sta InkLeft
    bra HaveEnds

    ;; From the first character, or the leftmost pixel,
    HasInk:
    lda TextPlace
    dec a
    cmp InkRight
    bmi HaveRight
    sta InkRight

    ;; to the last one.
    HaveRight:
    lda TextStart
    cmp InkLeft
    bpl HaveEnds
    sta InkLeft

    ;; Has both ends.
    HaveEnds:
    lda BoundsOnly
    beq HasImage
    rtl

    ;; The three lines' addresses.
    HasImage:
    lda InkLeft
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta Work
    pea 0
    pea 0
    pei (BufferRowBytes)
    pei (FontAscent)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    clc
    adc BufferData
    sta BaseLine
    pla
    adc BufferData + 2
    sta BaseLine + 2
    lda BaseLine
    clc
    adc Work
    sta BaseLine
    bcc SameBank
    inc BaseLine + 2

    ;; The line of the underline.
    SameBank:
    lda BaseLine
    clc
    adc BufferRowBytes
    sta BufferLine
    lda BaseLine + 2
.if ROM_VERSION = 3
    bcc HaveBank
    inc a

    ;; Has the bank.
    HaveBank:
.else
    adc #0
.endif
    sta BufferLine + 2
    sta LineBelow + 2
    lda BufferLine
    clc
    adc BufferRowBytes
    sta LineBelow
    bcc HaveBelow
    inc LineBelow + 2

    ;; The bytes of the line, less a word.
    HaveBelow:
    phb
    pei (BufferLine + 1)
    plb
    plb
    lda InkRight
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sec
    sbc Work
    bne ManyWords
    brl OneWord

    ;; From the last word to the first.
    ManyWords:
.if ROM_VERSION != 0
    sta RowSpan
.endif
    tay
    lda (BufferLine),y
    xba
    lsr a
    xba
    sta Work

    ;; The pixels of the word, and those left and right of them, and the pixels of the lines above and below.
    NextWord:
    stz CarryBit
    lda (BufferLine),y
    xba
    asl a
    xba
    ora Work
    sta Work
    bcc NoCarry
    lda #$0100
    sta CarryBit

    ;; The lines above and below.
    NoCarry:
    lda [LineBelow],y
    and SecondLine
    ora [BaseLine],y
    ora Work
    sta Work
    dey
    dey
    lda (BufferLine),y
    xba
    lsr a
    xba
    ora CarryBit
    sta CarryBit
    bcc HaveGaps
    lda #$0080
    ora Work
    sta Work

    ;; The underline goes where they are not.
    HaveGaps:
    lda Work
    eor #$FFFF
    iny
    iny
    ora (BufferLine),y
    sta (BufferLine),y
    dey
    dey
    beq FirstWord
    lda CarryBit
    sta Work
    bra NextWord

    ;; The first word.
    FirstWord:
    lda [LineBelow]
    and SecondLine
    ora [BaseLine]
    ora CarryBit
    sta CarryBit
    lda (BufferLine)
    xba
    asl a
    xba
    ora CarryBit
    eor #$FFFF
    ora (BufferLine)
    sta (BufferLine)
    bra CutEnds

    ;; The line has one word.
    OneWord:
.if ROM_VERSION != 0
    sta RowSpan
.endif
    lda [LineBelow]
    and SecondLine
    ora [BaseLine]
    sta Work
    lda (BufferLine)
    xba
    tax
    lsr a
    xba
    ora Work
    sta Work
    txa
    asl a
    xba
    ora Work
    eor #$FFFF
    ora (BufferLine)
    sta (BufferLine)

    ;; Cuts the underline at its ends.
    CutEnds:
.if ROM_VERSION = 0

    ; This ROM leaves them, to the ends of their words.
.else
    lda InkLeft
    and #15
    asl a
    tax
    lda l:FIRMWARE_BANK + SpanFirstBits,x
    and (BufferLine)
    sta (BufferLine)
    lda InkRight
    and #15
    asl a
    tax
    lda l:FIRMWARE_BANK + SpanLastBits,x
    ldy RowSpan
    and (BufferLine),y
    sta (BufferLine),y
.endif
    plb
    rtl
.endproc

;; Adds the image of a character to the text buffer, and moves the place, through <AddCharacterVector>.
;; In: Character = the character
.proc AddCharacter
    ;; The first bit of the character in the font's image.
    ImagePlace = $2C

    ;; Its place in a word.
    ImageBit = $2E

    phb
    lda TextPlace
    sta CharacterPlace
    jsl FindCharacterVector
    tax
    and #$FF
    clc
    adc TextPlace
    sta TextPlace
    lda [FontPlaces],y
    sta ImagePlace
    iny
    iny
    lda [FontPlaces],y
    dec a
    tay
    sec
    sbc ImagePlace
    bpl HasImage
    brl Done

    ;; Where the image goes.
    HasImage:
    sta Work
    txa
    xba
    and #$FF
    clc
    adc FontKern
    clc
    adc CharacterPlace
    sta CharacterPlace
    cmp InkLeft
    bpl HaveLeft
    sta InkLeft

    ;; Is it the leftmost pixel?
    HaveLeft:
    clc
    adc Work
    cmp InkRight
    bmi HaveRight
    sta InkRight

    ;; Is it the rightmost one? The first and last words of the character in the font's image.
    HaveRight:
    lda ImagePlace
    and #15
    sta ImageBit
    asl a
    tax
    lda l:FIRMWARE_BANK + SpanFirstBits,x
    sta CharacterFirstBits
    lda ImagePlace
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta CharacterFirst
    clc
    adc FontBits
    sta CharacterLine
    lda FontBits + 2
.if ROM_VERSION = 3
    bcc HaveBank
    inc a

    ;; Has the bank.
    HaveBank:
.else
    adc #0
.endif
    sta CharacterLine + 2
    tya
    and #15
    asl a
    tax
    lda l:FIRMWARE_BANK + SpanLastBits,x
    sta CharacterLastBits
    lda CharacterPlace
    lsr a
    lsr a
    lsr a
    and #$FFFE
    tax
    lda CharacterPlace
    and #15
    sec
    sbc ImageBit
    bpl HaveShift
    clc
    adc #16
    dex
    dex

    ;; The shift from the font's image to the buffer.
    HaveShift:
    asl a
    sta PixelShift
    txa
    clc
    adc BufferData
    sta BufferLine
    lda BufferData + 2
.if ROM_VERSION = 3
    bcc HaveLineBank
    inc a

    ;; Has the bank.
    HaveLineBank:
.else
    adc #0
.endif
    sta BufferLine + 2
    pei (BufferLine + 1)
    plb
    plb
    lda FontHeight
    sta LinesLeft
    tya
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sec
    sbc CharacterFirst
    bne ManyWords
    brl OneWord

    ;; The image has more than one word.
    ManyWords:
    sta RowSpan

    ;; The first word of the line.
    NextLine:
    ldy #0
    lda [CharacterLine]
    and CharacterFirstBits
    beq SkipWord

    ;; Adds a word in two parts.
    AddWord:
    sta CharacterBits
    jsl FIRMWARE_BANK + ShiftWord
    ora (BufferLine),y
    sta (BufferLine),y
    lda CharacterBits
    jsl FIRMWARE_BANK + ShiftCarry
    iny
    iny
    ora (BufferLine),y
    sta (BufferLine),y

    ;; Is the last word next?
    CheckLast:
    cpy RowSpan
    beq LastWord
    lda [CharacterLine],y
    bne AddWord

    ;; The word is empty.
    SkipWord:
    iny
    iny
    bra CheckLast

    ;; The last word of the line.
    LastWord:
    lda [CharacterLine],y
    and CharacterLastBits
    beq LineDone
    sta CharacterBits
    jsl FIRMWARE_BANK + ShiftWord
    ora (BufferLine),y
    sta (BufferLine),y
    lda CharacterBits
    jsl FIRMWARE_BANK + ShiftCarry
    iny
    iny
    ora (BufferLine),y
    sta (BufferLine),y

    ;; The next line.
    LineDone:
    dec LinesLeft
    beq Done
    lda BufferLine
    clc
    adc BufferRowBytes
    sta BufferLine
    bcc SameBank
    inc BufferLine + 2
    pei (BufferLine + 1)
    plb
    plb

    ;; The font's image.
    SameBank:
    lda CharacterLine
    clc
    adc FontRowBytes
    sta CharacterLine
    bcc GoOn
    inc CharacterLine + 2

    ;; Goes on.
    GoOn:
    bra NextLine

    ;; The image has one word.
    OneWord:
    lda CharacterLastBits
    and CharacterFirstBits
    sta CharacterFirstBits
    ldy #2

    ;; A line of it.
    NextSingle:
    lda [CharacterLine]
    and CharacterFirstBits
    beq SingleDone
    sta CharacterBits
    jsl FIRMWARE_BANK + ShiftWord
    ora (BufferLine)
    sta (BufferLine)
    lda CharacterBits
    jsl FIRMWARE_BANK + ShiftCarry
    ora (BufferLine),y
    sta (BufferLine),y

    ;; The next line.
    SingleDone:
    dec LinesLeft
    beq Done
    lda BufferLine
    clc
    adc BufferRowBytes
    sta BufferLine
    bcc SameBankToo
    inc BufferLine + 2
    pei (BufferLine + 1)
    plb
    plb

    ;; The font's image.
    SameBankToo:
    lda CharacterLine
    clc
    adc FontRowBytes
    sta CharacterLine
    bcc GoOnToo
    inc CharacterLine + 2

    ;; Goes on.
    GoOnToo:
    bra NextSingle

    ;; Returns.
    Done:
    plb
    rtl
.endproc

;; Gives the text buffer the size for characters of <NewBufferWidth> and <NewBufferLines>, through
;; <SizeTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
.proc SizeTextBuffer
    ;; The most that the text may be wider than the image.
    NewReach = $D2

    lda NewBufferForced
    bne Forced
    lda NewBufferWidth
    clc
    adc NewBufferWidth
    adc NewBufferWidth
    adc #36
    sta NewReach
    bra HaveReach

    ;; The program sets the width itself.
    Forced:
    lda NewBufferWidth
    sta NewReach

    ;; The bytes of a line: four pixels for each byte of the widest image.
    HaveReach:
    lda NewReach
    inc a
    clc
    adc MaximumWidth
    asl a
    asl a
    lsr a
    lsr a
    lsr a
    and #$FFFE
    sta BufferRowBytes
    pea 0
    pea 0
    pei (BufferRowBytes)
    pei (NewBufferLines)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pei (TextBufferHandle + 2)
    pei (TextBufferHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc HaveMemory
    rtl

    ;; Has the memory.
    HaveMemory:
    lda NewBufferLines
    sta TextBufferLines
    lda BufferRowBytes
    lsr a
    sta TextBufferWords
    lda NewBufferForced
    bne KeepWidth
    lda #0
    ldx #QUICKDRAW_PAGE_1
    sta <TextBufferForced,x
    bra Clear

    ;; Keeps the program's width.
    KeepWidth:
    lda NewBufferWidth
    ldx #QUICKDRAW_PAGE_1
    sta <TextBufferForced,x

    ;; Clears the buffer.
    Clear:
    ldx TextBufferHandle + 2
    lda TextBufferHandle
.if ROM_VERSION = 0
    jsr LockHandle
.else
    jsr ReadHandle
.endif
    stx BufferData + 2
    sta BufferData
.if ROM_VERSION = 3
    stz InkLeft
.else
    lda #0
    sta InkLeft
.endif
    lda TextBufferWords
    dec a
    sta InkRight
    lda TextBufferLines
    sta FontHeight
    jsl ClearTextBufferVector
.if ROM_VERSION = 0
    ldx TextBufferHandle + 2
    lda TextBufferHandle
    jsr UnlockHandle
.endif
    clc
    lda #0
    rtl
.endproc

;; Gives the text buffer lines and words, through <SetTextBufferVector>.
;; Out: A = 0 or the error, carry = set for an error
.proc SetTextBuffer
    pea 0
    pea 0
    lda NewBufferWords
    asl a
    sta BufferRowBytes
    pha
    pei (NewBufferLines)
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pei (TextBufferHandle + 2)
    pei (TextBufferHandle)
    ldx #TOOL_SET_HANDLE_SIZE
    jsl ToolDispatcher
    bcc HaveMemory
    rtl

    ;; Has the memory.
    HaveMemory:
    lda NewBufferLines
    sta TextBufferLines
    lda NewBufferWords
    sta TextBufferWords
    lda NewBufferForced
    ldx #QUICKDRAW_PAGE_1
    sta <TextBufferForced,x
    ldx TextBufferHandle + 2
    lda TextBufferHandle
.if ROM_VERSION = 0
    jsr LockHandle
.else
    jsr ReadHandle
.endif
    stx BufferData + 2
    sta BufferData
.if ROM_VERSION = 3
    stz InkLeft
.else
    lda #0
    sta InkLeft
.endif
    lda TextBufferWords
    dec a
    sta InkRight
    lda TextBufferLines
    sta FontHeight
    jsl ClearTextBufferVector
.if ROM_VERSION = 0
    ldx TextBufferHandle + 2
    lda TextBufferHandle
    jsr UnlockHandle
.endif
    clc
    lda #0
    rtl
.endproc
