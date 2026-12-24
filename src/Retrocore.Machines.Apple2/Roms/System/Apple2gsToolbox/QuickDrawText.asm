; retrocore: style=strict
;; Text: the calls to draw and to measure it, and what they know of the font ($64CD-$6DCD). A font has an image with
;; all its characters side by side.

;; Unlocks the font of the port. The later ROMs leave it as it was.
;; Uses: A, X, Y
.macro UnlockFont
    ldy #PORT_FONT + 2
    lda [Port],y
    tax
    dey
    dey
    lda [Port],y
    jsr UnlockHandle
.endmacro

;; Finds how far a character may reach over the clip, as `FindTextReach` does in the later ROMs: the most that the font
;; has, and the port's extra widths, with one more. ROM 00 has this in line.
;; Out: A = the reach
.macro FindReach
    ldx #QUICKDRAW_PAGE_1
    lda <TextBufferForced,x
    bne @HaveReach
    lda CharacterReach
    cmp FontWidest
    bpl @HaveWidest
    lda FontWidest

    @HaveWidest:
    clc
    adc BoldExtra
    clc
    adc CharacterExtra + 2
    ldx CharacterExtra
    beq @AddSpace
    inc a

    @AddSpace:
    clc
    adc SpaceExtra + 2
    ldx SpaceExtra
    beq @HaveReach
    inc a

    @HaveReach:
    inc a
.endmacro

;; CharWidth: gives the width of a character.
;; Out: A = 0, carry = clear
.proc CharWidth
    ;; The character.
    GivenCharacter = $09

    ;; The width.
    Width = $0B

    StartQuickDrawCall 2
    lda GivenCharacter,s
.if ROM_VERSION = 3
    and #$FF
.endif
    sta Character
    lda #TEXT_CHARACTER
    jsl FIRMWARE_BANK + CallMeasure
    lda MeasuredWidth
    sta Width,s
    jmp ReturnBusy2::PullPage
.endproc

;; StringWidth: gives the width of a string with its length.
;; Out: A = 0, carry = clear
.proc StringWidth
    ;; The address of the text: its length in a byte, and then the characters.
    GivenText = $09

    ;; The width.
    Width = $0D

    StartQuickDrawCall 4
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda [OutputText]
    and #$FF
    sta TextLength
    inc OutputText
    bne HaveText
    inc OutputText + 2

    ;; The text is after its length.
    HaveText:
    lda #TEXT_COUNTED
    jsl FIRMWARE_BANK + CallMeasure
    lda MeasuredWidth
    sta Width,s
    jmp ReturnBusy4::PullPage
.endproc

;; TextWidth: gives the width of a count of characters.
;; Out: A = 0, carry = clear
.proc TextWidth
    ;; The count of characters.
    GivenLength = $09

    ;; The address of the text.
    GivenText = $0B

    ;; The width.
    Width = $0F

    StartQuickDrawCall 6
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda GivenLength,s
    sta TextLength
    lda #TEXT_COUNTED
    jsl FIRMWARE_BANK + CallMeasure
    lda MeasuredWidth
    sta Width,s
    jmp ReturnBusy6::PullPage
.endproc

;; CStringWidth: gives the width of a string that a zero byte ends.
;; Out: A = 0, carry = clear
.proc CStringWidth
    ;; The address of the text, which a zero byte ends.
    GivenText = $09

    ;; The width.
    Width = $0D

    StartQuickDrawCall 4
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda #TEXT_ZERO_ENDED
    jsl FIRMWARE_BANK + CallMeasure
    lda MeasuredWidth
    sta Width,s
    jmp ReturnBusy4::PullPage
.endproc

;; Goes to the standard procedure that measures text: the vector or the program's own.
;; In: A = the kind of text
;; Out: MeasuredWidth = the width
.proc CallMeasure
    sta Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdTxMeasVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #40
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Measures text, through <StdTxMeasVector>.
;; In: Verb = the kind of text
;; Out: MeasuredWidth = the width
.proc StdTxMeas
    lda Verb
    asl a
    tax
    jmp (MeasureRoutines,x)
.endproc

;; The routine for each kind of text.
MeasureRoutines:
    .word MeasureCharacter, MeasureCharacters, MeasureCharacters

;; Measures one character.
;; Out: MeasuredWidth = the width
.proc MeasureCharacter
.if ROM_VERSION = 3
    lda #0
.endif
    jsl ReadFontVector
    jsl FindCharacterVector
    and #$FF
    sta MeasuredWidth
.if ROM_VERSION = 0
    UnlockFont
.endif
    rtl
.endproc

;; Measures a text.
;; Out: MeasuredWidth = the width
.proc MeasureCharacters
    stz PenLeft
    jsl NextCharacterVector
    bcs HaveWidth
.if ROM_VERSION = 3
    lda #0
.endif
    jsl ReadFontVector
    jsl SkipCharactersVector
.if ROM_VERSION = 0
    UnlockFont
.endif

    ;; The width is what the pen would move.
    HaveWidth:
    lda PenLeft
    sta MeasuredWidth
    rtl
.endproc

;; DrawChar: draws a character.
;; Out: A = 0, carry = clear
.proc DrawChar
    ;; The character.
    GivenCharacter = $09

    StartQuickDrawCall 2
    lda GivenCharacter,s
    sta Character
    lda #TEXT_CHARACTER
    jsl FIRMWARE_BANK + CallText
    jmp ReturnBusy2::PullPage
.endproc

;; DrawString: draws a string with its length.
;; Out: A = 0, carry = clear
.proc DrawString
    ;; The address of the text: its length in a byte, and then the characters.
    GivenText = $09

    StartQuickDrawCall 4
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda [OutputText]
    and #$FF
    sta TextLength
    inc OutputText
    bne HaveText
    inc OutputText + 2

    ;; The text is after its length.
    HaveText:
    lda #TEXT_COUNTED
    jsl FIRMWARE_BANK + CallText
    jmp ReturnBusy4::PullPage
.endproc

;; DrawText: draws a count of characters.
;; Out: A = 0, carry = clear
.proc DrawText
    ;; The count of characters.
    GivenLength = $09

    ;; The address of the text.
    GivenText = $0B

    StartQuickDrawCall 6
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda GivenLength,s
    sta TextLength
    lda #TEXT_COUNTED
    jsl FIRMWARE_BANK + CallText
    jmp ReturnBusy6::PullPage
.endproc

;; DrawCString: draws a string that a zero byte ends.
;; Out: A = 0, carry = clear
.proc DrawCString
    ;; The address of the text, which a zero byte ends.
    GivenText = $09

    StartQuickDrawCall 4
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda #TEXT_ZERO_ENDED
    jsl FIRMWARE_BANK + CallText
    jmp ReturnBusy4::PullPage
.endproc

;; Goes to the standard procedure that draws text: the vector or the program's own.
;; In: A = the kind of text
.proc CallText
    sta Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdTextVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #0
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Draws text, through <StdTextVector>.
;; In: Verb = the kind of text
.proc StdText
    lda #0
    jsl ShapeHookVector
    lda Verb
    asl a
    tax
    jmp (TextRoutines,x)
.endproc

;; The routine for each kind of text.
TextRoutines:
    .word DrawOneCharacter, DrawCharacters, DrawCharacters

;; Draws one character, through <DrawOneCharacterVector>.
.proc DrawOneCharacter
    jsl CopyPortHeadVector
    jsl LockPortRegionsVector
.if ROM_VERSION = 3
    lda #$FFFF
.endif
    jsl ReadFontVector
    ldy #PORT_PEN_PLACE + 2
    lda [Port],y
    sta PenLeft
    jsl ClipTextVector
    bcc Visible

    ; Nothing shows: only moves the pen.
    jsl FindCharacterVector
    and #$FF
    clc
    adc PenLeft
    ldy #PORT_PEN_PLACE + 2
    sta [Port],y
    bra Done

    ;; Makes the character in the text buffer, and moves the pen.
    Visible:
.if ROM_VERSION = 3
    php
    bit FontFlags
    bvs FontIsFast
    plp
    bra UseBuffer

    ;; The font is fast. Can it draw here?
    FontIsFast:
    plp
    bvc ReadWholeFont
    brl DrawOneFast

    ;; Takes the font as it is in the ROM or in the port.
    ReadWholeFont:
    lda #0
    jsl ReadFontVector

    ;; Draws with the text buffer.
    UseBuffer:
.endif
.if ROM_VERSION != 0
    jsl FindTextReachVector
.endif
    jsl StartTextBufferVector
    jsl AddCharacterVector
    lda TextPlace
    clc
    adc BufferLeft
    ldy #PORT_PEN_PLACE + 2
    sta [Port],y
    jsl StyleTextVector
    jsl ClipTextBufferVector
    bcs ClearBuffer
    jsl PlaceTextBufferVector
    jsl DrawTextBufferVector

    ;; Clears the text buffer for the next text.
    ClearBuffer:
    jsl ClearUsedTextVector

    ;; Unlocks the regions.
    Done:
.if ROM_VERSION = 0
    UnlockFont
.endif
    jsl UnlockClippingRegionsVector
    rtl
.endproc

.if ROM_VERSION = 3
.include "QuickDrawFastText.asm"
.endif

;; Draws a text, through <DrawCharactersVector>. Characters left of the clip only move the pen, and the text buffer
;; has those up to the clip's right edge.
.proc DrawCharacters
    jsl NextCharacterVector
    bcc HasText
    rtl

    ;; There is a character.
    HasText:
    jsl CopyPortHeadVector
    jsl LockPortRegionsVector
.if ROM_VERSION = 3
    lda #$FFFF
.endif
    jsl ReadFontVector
    ldy #PORT_PEN_PLACE + 2
    lda [Port],y
    sta PenLeft
    jsl ClipTextVector
    bcc Visible
    jsl SkipCharactersVector
    brl Done

    ;; The columns where a character can reach into the clip.
    Visible:
.if ROM_VERSION = 3
    php
    bit FontFlags
    bvs FontIsFast
    plp
    bra UseBuffer

    ;; The font is fast. Can it draw here?
    FontIsFast:
    plp

    ; Nothing uses this.
    ldy #PORT_FONT + 2
    bvc ReadWholeFont
    brl DrawCharactersFast

    ;; Takes the font as it is in the ROM or in the port.
    ReadWholeFont:
    lda #0
    jsl ReadFontVector

    ;; Draws with the text buffer.
    UseBuffer:
.endif
.if ROM_VERSION = 0
    FindReach
.else
    jsl FindTextReachVector
    ldx #QUICKDRAW_PAGE_2
    lda <TextReach,x
.endif
    sta Work
    lda DrawRight
    clc
    adc Work
    cmp PenLeft
    bpl CanReach
    jsl SkipCharactersVector
    brl Done

    ;; The text starts to the left of the right edge.
    CanReach:
    sta ClipRight
    lda DrawLeft
    sec
    sbc Work
    sta ClipLeft

    ;; Is the character near the left edge?
    NextLeft:
    lda PenLeft
    cmp ClipLeft
    bpl FromHere
    jsl FindCharacterVector
    and #$FF
    clc
    adc PenLeft
    sta PenLeft
    jsl NextCharacterVector
    bcc NextLeft
    brl Done

    ;; Starts the text buffer at this character.
    FromHere:
    jsl StartTextBufferVector
    lda ClipRight
    sec
    sbc BufferLeft
    sta TextLimit

    ;; Adds a character to the buffer.
    NextCharacterIn:
    jsl AddCharacterVector
    jsl NextCharacterVector
    bcc CheckLimit
    lda TextPlace
    clc
    adc BufferLeft
    sta PenLeft
    bra DrawBuffer

    ;; Goes on up to the right edge.
    CheckLimit:
    lda TextLimit
    cmp TextPlace
    bpl NextCharacterIn
    lda TextPlace
    clc
    adc BufferLeft
    sta PenLeft
    jsl SkipCharactersVector

    ;; Draws the buffer.
    DrawBuffer:
    jsl StyleTextVector
    jsl ClipTextBufferVector
    bcs ClearBuffer
    jsl PlaceTextBufferVector
    jsl DrawTextBufferVector

    ;; Clears the text buffer for the next text.
    ClearBuffer:
    jsl ClearUsedTextVector

    ;; Moves the pen, and unlocks the regions.
    Done:
    lda PenLeft
    ldy #PORT_PEN_PLACE + 2
    sta [Port],y
.if ROM_VERSION = 0
    UnlockFont
.endif
    jsl UnlockClippingRegionsVector
    rtl
.endproc

.if ROM_VERSION = 3
;; Draws a text with the fast font, as far as its characters are in the clip and in the image. <DrawCharacters> draws
;; the rest with the text buffer.
;; In: PenLeft = the pen's column, Character = the first character
.proc DrawCharactersFast
    ; <DrawOneFast> returns for the next one.
    lda #$FFFF
    sta MoreCharacters
    ldy #PORT_PEN_PLACE
    lda [Port],y
    clc
    adc FontDescent
    cmp DrawBottom
    beq HaveBottom
    bpl NotFast

    ;; The bottom shows. Do the top and the left edge?
    HaveBottom:
    sta DrawBottom
    sec
    sbc FontDescent
    sbc FontAscent
    sta FastLine
    cmp DrawTop
    bmi NotFast
    sta DrawTop
    lda PenLeft
    sta FastColumn
    cmp DrawLeft
    bmi NotFast
    sta DrawLeft
    jsl FindCharacterVector
    cmp #FAST_FONT_WIDEST + 1
    bcc HaveWidth
    lda #FAST_FONT_WIDEST

    ;; Does the first character's right edge show?
    HaveWidth:
    clc
    sta FastWidth
    adc FastColumn
    cmp DrawRight
    bpl NotFast
    bra FirstShows

    ;; It doesn't show as a whole.
    NotFast:
    brl DrawCharacters::ReadWholeFont

    ;; The next one doesn't show as a whole.
    StopHere:
    jsl UnshieldCursorVector
    brl DrawCharacters::ReadWholeFont

    ;; The line and the column in the image.
    FirstShows:
    lda FastLine
    sec
    sbc BoundsTop
    bmi NotFast
    sta FastLine
    lda FastColumn
    sec
    sbc BoundsLeft
    bmi NotFast
    sta FastColumn
    jsl ShieldCursorVector
    lda PortRowBytes

    ; For a line of the screen: 32 times the line's number, and 128 times.
    cmp #160
    bne Multiply
    lda FastLine
    cmp #400
    bcs OtherLine
    asl a
    asl a
    asl a
    asl a
    asl a
    sta LineProduct
    asl a
    asl a
    clc
    adc LineProduct
    ldx #0
    bra HaveLine

    ;; Any other line of the screen.
    OtherLine:
    lda PortRowBytes

    ;; Multiplies the line's number by the size of a line.
    Multiply:
    sta LineFactor
    lda FastLine
    sta LineProduct
    jsr MultiplyLine

    ;; Keeps the address of the line.
    HaveLine:
    adc PortImage
    sta LineProduct
    txa
    adc PortImage + 2
    sta LineProduct + 2
    bra DrawIt

    ;; Does the next character's right edge show?
    NextOne:
    lda PenLeft
    sta FastColumn
    jsl FindCharacterVector
    cmp #FAST_FONT_WIDEST + 1
    bcc HaveNextWidth
    lda #FAST_FONT_WIDEST

    ;; Has its width.
    HaveNextWidth:
    sta FastWidth
    adc FastColumn
    cmp DrawRight
    bpl StopHere
    lda FastColumn
    sec
    sbc BoundsLeft
    bmi StopHere
    sta FastColumn

    ;; Draws it.
    DrawIt:
    lda LineProduct + 2
    sta FastTarget + 2
    lda FastColumn
    lsr a
    lsr a
    clc
    adc LineProduct
    sta FastTarget
    bcc Place
    inc FastTarget + 2

    ;; The byte with the first pixel is in <FastTarget>.
    Place:
    jsr DrawOneFast::DrawCharacter
    jsl NextCharacterVector
    bcc GoOn
    jsl UnshieldCursorVector
    brl DrawCharacters::Done

    ;; There is another one.
    GoOn:
    brl NextOne
.endproc
.endif

.if ROM_VERSION != 0
;; Finds how far a character may reach over the clip: the most that the font has, and the port's extra widths, through
;; <FindTextReachVector>.
;; Out: TextReach = the reach, and one more
.proc FindTextReach
    ldx #QUICKDRAW_PAGE_1
    lda <TextBufferForced,x
    bne HaveReach
    lda CharacterReach
    cmp FontWidest
    bpl HaveWidest
    lda FontWidest

    ;; The larger one of the reach and the widest character.
    HaveWidest:
    clc
    adc BoldExtra
    clc
    adc CharacterExtra + 2
    ldx CharacterExtra
    beq AddSpace
    inc a

    ;; A fraction counts as a pixel.
    AddSpace:
    clc
    adc SpaceExtra + 2
    ldx SpaceExtra
    beq HaveReach
    inc a

    ;; Keeps it.
    HaveReach:
    inc a
    ldx #QUICKDRAW_PAGE_2
    sta <TextReach,x
    rtl
.endproc
.endif

;; CharBounds: finds the rectangle around a character, as it would be drawn at the pen.
;; Out: A = 0, carry = clear
.proc CharBounds
    ;; The address for the rectangle.
    Rectangle = $09

    ;; The character.
    GivenCharacter = $0D

    StartQuickDrawCall 6
    lda GivenCharacter,s
    sta Character
    lda Rectangle,s
    sta Result
    lda Rectangle + 2,s
    sta Result + 2
    lda #TEXT_CHARACTER
    jsl FIRMWARE_BANK + CallTextBounds
    jmp ReturnBusy6::PullPage
.endproc

;; StringBounds: finds the rectangle around a string with its length.
;; Out: A = 0, carry = clear
.proc StringBounds
    ;; The address for the rectangle.
    Rectangle = $09

    ;; The address of the text: its length in a byte, and then the characters.
    GivenText = $0D

    StartQuickDrawCall 8
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda [OutputText]
    and #$FF
    sta TextLength
    inc OutputText
    bne HaveText
    inc OutputText + 2

    ;; The text is after its length.
    HaveText:
    lda Rectangle,s
    sta Result
    lda Rectangle + 2,s
    sta Result + 2
    lda #TEXT_COUNTED
    jsl FIRMWARE_BANK + CallTextBounds
    jmp ReturnBusy8::PullPage
.endproc

;; TextBounds: finds the rectangle around a count of characters.
;; Out: A = 0, carry = clear
.proc TextBounds
    ;; The address for the rectangle.
    Rectangle = $09

.if ROM_VERSION = 0
    ; A bug of Apple's: both places are one too low, so the count and the address are of the wrong bytes.

    ;; The count of characters.
    GivenLength = $0C

    ;; The address of the text.
    GivenText = $0E
.else
    ;; The count of characters.
    GivenLength = $0D

    ;; The address of the text.
    GivenText = $0F
.endif

    StartQuickDrawCall 10
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda GivenLength,s
    sta TextLength
    lda Rectangle,s
    sta Result
    lda Rectangle + 2,s
    sta Result + 2
    lda #TEXT_COUNTED
    jsl FIRMWARE_BANK + CallTextBounds
    jmp ReturnBusy10::PullPage
.endproc

;; CStringBounds: finds the rectangle around a string that a zero byte ends.
;; Out: A = 0, carry = clear
.proc CStringBounds
    ;; The address for the rectangle.
    Rectangle = $09

    ;; The address of the text, which a zero byte ends.
    GivenText = $0D

    StartQuickDrawCall 8
    lda GivenText,s
    sta OutputText
    lda GivenText + 2,s
    sta OutputText + 2
    lda Rectangle,s
    sta Result
    lda Rectangle + 2,s
    sta Result + 2
    lda #TEXT_ZERO_ENDED
    jsl FIRMWARE_BANK + CallTextBounds
    jmp ReturnBusy8::PullPage
.endproc

;; Goes to the standard procedure that finds the bounds of text: the vector or the program's own.
;; In: A = the kind of text
.proc CallTextBounds
    sta Verb
    jsr FindProcedures
    bcs OwnProcedure
    jml StdTxBndsVector

    ;; The program has its own.
    OwnProcedure:
    phb
    ldy #44
    lda [Work],y
    pha
    iny
    lda [Work],y
    sta 2,s
    rtl
.endproc

;; Finds the bounds of text, through <StdTxBndsVector>.
;; In: Verb = the kind of text, Result = the rectangle's address
.proc StdTxBnds
    lda Verb
    asl a
    tax
    jmp (BoundsRoutines,x)
.endproc

;; The routine for each kind of text.
BoundsRoutines:
    .word OneCharacterBounds, CharactersBounds, CharactersBounds

;; Finds the bounds of one character: its image, and what the pen moves, through <OneCharacterBoundsVector>.
.proc OneCharacterBounds
.if ROM_VERSION = 3
    lda #0
.endif
    jsl ReadFontVector
    ldy #PORT_PEN_PLACE + 2
    lda [Port],y
    sta TextStart
    jsl FindCharacterVector
    tax
    and #$FF
    clc
    adc TextStart
    sta TextPlace
    lda [FontPlaces],y
    sta Work + 2
    iny
    iny
    lda [FontPlaces],y
    sec
    sbc Work + 2
    bne HasImage
    brl SetBounds

    ;; Where the image starts and ends.
    HasImage:
    sta Work2
    txa
    xba
    and #$FF
    clc
    adc FontKern
    clc
    adc TextStart
    sta InkLeft
    clc
    adc Work2
    sta InkRight
    jsl StyleBoundsVector
    lda InkLeft
    cmp TextStart
    bpl HaveLeft
    sta TextStart

    ;; The left edge.
    HaveLeft:
    lda InkRight
    cmp TextPlace
    bmi SetBounds
    sta TextPlace

    ;; Writes the rectangle.
    SetBounds:
    lda TextStart
    ldy #2
    sta [Result],y
    lda TextPlace
    ldy #6
    sta [Result],y
    ldy #PORT_PEN_PLACE
    lda [Port],y
    tax
    sec
    sbc FontAscent
    ldy #0
    sta [Result],y
    txa
    clc
    adc FontDescent
    ldy #4
    sta [Result],y
.if ROM_VERSION = 0
    UnlockFont
.endif
    rtl
.endproc

;; Finds the bounds of a text, through <CharactersBoundsVector>.
.proc CharactersBounds
    ldy #PORT_PEN_PLACE + 2
    lda [Port],y
    sta TextStart
    sta TextPlace
    lda #HIGHEST_COORDINATE
    sta InkLeft
    lda #LOWEST_COORDINATE
    sta InkRight
    jsl NextCharacterVector
    bcc HasText
    brl AllMeasured

    ;; There is a character.
    HasText:
.if ROM_VERSION = 3
    lda #0
.endif
    jsl ReadFontVector

    ;; Looks at a character.
    NextCharacterIn:
    jsl FindCharacterVector
    tax
    and #$FF
    sta Work
    lda TextPlace
    sta CharacterPlace
    clc
    adc Work
    sta TextPlace
    lda [FontPlaces],y
    sta Work + 2
    iny
    iny
    lda [FontPlaces],y
    sec
    sbc Work + 2
    bne HasImage
    brl NextOne

    ;; Where its image starts and ends.
    HasImage:
    sta Work2
    txa
    xba
    and #$FF
    clc
    adc FontKern
    clc
    adc CharacterPlace
    tax
    cmp InkLeft
    bpl HaveLeft
    sta InkLeft

    ;; Is it the leftmost place?
    HaveLeft:
    clc
    adc Work2
    cmp InkRight
    bmi NextOne
    sta InkRight

    ;; Is there another character?
    NextOne:
    jsl NextCharacterVector
    bcc NextCharacterIn
.if ROM_VERSION = 0
    UnlockFont
.endif
    jsl StyleBoundsVector

    ;; The larger one of the images and the pen's way.
    AllMeasured:
    lda InkLeft
    cmp TextStart
    bmi SetLeft
    lda TextStart

    ;; The left edge.
    SetLeft:
    ldy #2
    sta [Result],y
    lda InkRight
    cmp TextPlace
    bpl SetRight
    lda TextPlace

    ;; The right edge, and the lines.
    SetRight:
    ldy #6
    sta [Result],y
    ldy #PORT_PEN_PLACE
    lda [Port],y
    tax
    sec
    sbc FontAscent
    ldy #0
    sta [Result],y
    txa
    clc
    adc FontDescent
    ldy #4
    sta [Result],y
    rtl
.endproc

;; GetFontInfo: gives the lines above and below the base line, the widest character, and the lines between two lines
;; of text.
;; Out: A = 0, carry = clear
.proc GetFontInfo
    ;; The address for the four words.
    Record = $09

    StartQuickDrawCall 4
.if ROM_VERSION = 0
    jsl ReadFontVector
    lda Record,s
    sta Work
    lda Record + 2,s
    sta Work + 2
    lda FontAscent
    sta [Work]
    lda FontDescent
    ldy #2
    sta [Work],y
    lda FontWidest
    clc
    adc BoldExtra
    ldy #4
    sta [Work],y
    lda FontLeading
    ldy #6
    sta [Work],y
    UnlockFont
.else
    lda Record,s
    sta Work2
    lda Record + 2,s
    sta Work2 + 2
    jsl ReadFontInfoVector
.endif
    jmp ReturnBusy4::PullPage
.endproc

.if ROM_VERSION = 0
;; GetFontGlobals: gives the font's family, style, size, version, widest character and reach.
;; Out: A = 0, carry = clear
.proc GetFontGlobals
    ;; The address for the record.
    Record = $09

    StartQuickDrawCall 4
    ldy #PORT_FONT + 2
    lda [Port],y
    tax
    dey
    dey
    lda [Port],y
    jsr LockHandle
    sta FontHead
    stx FontHead + 2
    lda [FontHead]
    asl a
    clc
    adc FontHead
    sta FontData

    ; The first word is the offset to the second part, in words.
    lda FontHead + 2
    adc #0
    sta FontData + 2
    lda Record,s
    sta Work
    lda Record + 2,s
    sta Work + 2

    ; The words of the record.
    ldy #FONT_FAMILY
    lda [FontHead],y
    sta [Work]
    ldy #FONT_STYLE
    lda [FontHead],y
    ldy #2
    sta [Work],y
    ldy #FONT_SIZE
    lda [FontHead],y
    ldy #4
    sta [Work],y
    ldy #FONT_VERSION
    lda [FontHead],y
    ldy #6
    sta [Work],y
    ldy #FONT_WIDEST
    lda [FontData],y
    ldy #8
    sta [Work],y
    ldy #FONT_BOX_WIDTH
    lda [FontData],y
    ldy #10
    sta [Work],y
    UnlockFont
    jmp ReturnBusy4::PullPage
.endproc

;; GetFGSize: gives the size of the font's record for <GetFontGlobals>.
;; Out: A = 0, carry = clear
.proc GetFGSize
    ;; The size.
    Result = $09

    StartQuickDrawCall 0
    lda #12
    sta Result,s
    jmp ReturnBusy0::PullPage
.endproc

;; Finds the character's offset and width, with the text's style and the port's extra widths, through
;; <FindCharacterVector>.
;; In: Character = the character
;; Out: A = the offset in the high byte and the width in the low byte, Y = the character's offset in the tables
.proc FindCharacter
    lda Character
    cmp FirstCharacter
    bmi Missing
    cmp LastCharacter
    bmi HaveCharacter
    beq HaveCharacter

    ;; The font does not have it.
    Missing:
    lda LastCharacter
    inc a

    ;; Gets its entry.
    HaveCharacter:
    sec
    sbc FirstCharacter
    asl a
    tay
    lda [FontWidths],y
    cmp #$FFFF
    bne HaveEntry
    ldy MissingIndex
    lda [FontWidths],y

    ;; A character without a width gets none.
    HaveEntry:
    bit #$FF
    beq Done
    tax
    lda FontFlags
    bit #FONT_FLAG_FIXED_WIDTH
    beq OwnWidth
    txa
    and #$FF00

    ; The widest character's width.
    ora FontWidest
    tax

    ;; Adds the width for bold text.
    OwnWidth:
    txa
    clc
    adc BoldExtra
    tax

    ; The fractions add up from one character to the next.
    lda WidthFraction
    clc
    adc CharacterExtra
    sta WidthFraction
    txa
    adc CharacterExtra + 2
    ldx Character
    cpx #' '
    bne Done
    tax
    lda WidthFraction
    clc
    adc SpaceExtra
    sta WidthFraction
    txa
    adc SpaceExtra + 2

    ;; Returns.
    Done:
    rtl
.endproc
.else
;; Writes the four words of <GetFontInfo>, through <ReadFontInfoVector>.
;; In: Work2 = the address
.proc ReadFontInfo
.if ROM_VERSION = 3
    lda #0
.endif
    jsl ReadFontVector
    lda FontAscent
    sta [Work2]
    lda FontDescent
    ldy #2
    sta [Work2],y
    lda FontWidest
    clc
    adc BoldExtra
    ldy #4
    sta [Work2],y
    lda FontLeading
    ldy #6
    sta [Work2],y
    rtl
.endproc

;; GetFGSize: gives the size of the font's record for <GetFontGlobals>.
;; Out: A = 0, carry = clear
.proc GetFGSize
    ;; The size.
    Result = $09

    jsr StartCall
    jsl FontGlobalsSizeVector
    sta Result,s
    jmp ReturnBusy0::PullPage
.endproc

;; Gives the size of the record, through <FontGlobalsSizeVector>.
;; Out: A = the size
.proc FontGlobalsSize
.if ROM_VERSION = 3
    lda #14
.else
    lda #12
.endif
    rtl
.endproc

;; Gets the address of a handle.
;; In: A = the low word of the handle, X = the high word
;; Out: A = the low word of the address, X = the high word
.proc ReadHandle
    sta Work
    stx Work + 2
    ldy #2
    lda [Work],y
    tax
    lda [Work]
    rts
.endproc

;; GetROMFont: describes the font in the ROM.
;; Out: A = 0, carry = clear
.proc GetROMFont
    ;; The address for the description.
    Record = $09

    jsr StartCall
    lda Record,s
    sta Result
    lda Record + 2,s
    sta Result + 2
    jsl FIRMWARE_BANK + DescribeRomFont
    ldy #4
    jmp EndBusyCall
.endproc

;; Writes the description of the ROM's font.
;; In: Result = the address
.proc DescribeRomFont
    lda #$FFFE
    sta [Result]

    ; No style.
    lda #0
    ldy #2
    sta [Result],y
    lda #8
    ldy #4
    sta [Result],y

    ; The handle.
.if ROM_VERSION = 3
    lda #SystemFontPointer >> 16
.else
    lda #FIRMWARE_BANK >> 16
.endif
    ldy #8
    sta [Result],y
.if ROM_VERSION = 3
    lda #SystemFontPointer & $FFFF
.else
    lda #SystemFontPointer
.endif
    ldy #6
    sta [Result],y

    ; The name.
    lda #FIRMWARE_BANK >> 16
    ldy #12
    sta [Result],y
    lda #RomFontName
    ldy #10
    sta [Result],y

    ; The most that a character of the ROM's font may reach.
    lda #12
    ldy #14
    sta [Result],y
    rtl
.endproc

;; The name of the ROM's font, with its length.
RomFontName:
    .byte 7, "Shaston"

.if ROM_VERSION = 3
;; Finds the font of the port. For a fast font it is the one that has the text it can't draw.
;; Out: FontHead = the font's address
.proc FindFontHead
    ldy #PORT_FONT + 2
    lda [Port],y
    bpl NotFast
    sta Work + 2
    ldy #PORT_FONT
    lda [Port],y
    sta Work
    lda [Work]
    sta FontHead
    ldy #2
    lda [Work],y
    sta FontHead + 2
    ldy #FONT_IN_ROM
    lda [FontHead],y
    sta Work
    ldy #FONT_IN_ROM + 2
    lda [FontHead],y
    sta Work + 2
    bra HaveHandle

    ;; The port has the font's own handle.
    NotFast:
    sta Work + 2
    dey
    dey
    lda [Port],y
    sta Work

    ;; Reads it.
    HaveHandle:
    lda [Work]
    sta FontHead
    ldy #2
    lda [Work],y
    sta FontHead + 2
    rtl
.endproc
.endif

;; GetFontLore: gives as much of the record of <GetFontGlobals> as the caller has room for.
;; Out: A = 0, carry = clear
.proc GetFontLore
    ;; The bytes that the caller has room for.
    GivenSize = $09

    ;; The address of the record.
    Record = $0B

    ;; The bytes that are written.
    WrittenSize = $0F

    jsr StartCall
    lda GivenSize,s
    sta Work2
    lda Record,s
    sta Result
    lda Record + 2,s
    sta Result + 2
    jsl FIRMWARE_BANK + ReadFontLore
    lda Work2
    sta WrittenSize,s
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + ReturnBusy6::PullPage
.else
    ldy #6
    jmp EndBusyCall
.endif
.endproc

;; Writes the font's family, style, size, version, widest character and reach, and in ROM 03 the high word of the
;; offset to its widths.
;; In: Result = the address, Work2 = the bytes to write
;; Out: Work2 = the bytes that are written
.proc ReadFontLore
.if ROM_VERSION = 3
    jsl FIRMWARE_BANK + FindFontHead
.else
    ldy #PORT_FONT + 2
    lda [Port],y
    sta Work2 + 2
    dey
    dey
    lda [Port],y
    sta Work
    lda [Work]
    sta FontHead
    ldy #2
    lda [Work],y
    sta FontHead + 2
.endif
    lda [FontHead]
    asl a
    clc
    adc FontHead
    sta FontData

    ; The first word is the offset to the second part, in words.
    lda FontHead + 2
.if ROM_VERSION = 3
    bcc HaveBank
    inc a

    ;; Has the bank.
    HaveBank:
.else
    adc #0
.endif
    sta FontData + 2
    ldx Work2
    stz Work2
    dex
    dex
    bpl Family
    brl Done

    ;; There is room for the family.
    Family:
    ldy #FONT_FAMILY
    lda [FontHead],y
    ldy #0
    sta [Result],y
    inc Work2
    inc Work2
    dex
    dex
    bpl Style
    brl Done

    ;; The style.
    Style:
    ldy #FONT_STYLE
    lda [FontHead],y
    ldy #2
    sta [Result],y
    inc Work2
    inc Work2
    dex
    dex
    bpl Size
.if ROM_VERSION = 3
    bra Done
.else
    brl Done
.endif

    ;; The size.
    Size:
    ldy #FONT_SIZE
    lda [FontHead],y
    ldy #4
    sta [Result],y
    inc Work2
    inc Work2
    dex
    dex
    bpl Version
.if ROM_VERSION = 3
    bra Done
.else
    brl Done
.endif

    ;; The version.
    Version:
    ldy #FONT_VERSION
    lda [FontHead],y
    ldy #6
    sta [Result],y
    inc Work2
    inc Work2
    dex
    dex
    bpl Widest
.if ROM_VERSION = 3
    bra Done
.else
    brl Done
.endif

    ;; The width of the widest character.
    Widest:
    ldy #FONT_WIDEST
    lda [FontData],y
    ldy #8
    sta [Result],y
    inc Work2
    inc Work2
    dex
    dex
    bpl Reach
.if ROM_VERSION = 3
    bra Done
.else
    brl Done
.endif

    ;; The most that a character may reach.
    Reach:
    ldy #FONT_REACH
    lda [FontHead],y
    ldy #10
.if ROM_VERSION = 3
    sta [Result],y
    inc Work2
    inc Work2
    dex
    dex
    bpl HighWord
    bra Done

    ;; The high word of the offset to the widths, if the font has it.
    HighWord:
    ldy #FONT_VERSION
    lda [FontHead],y
    cmp #FONT_VERSION_LARGE
    bmi Done
    ldy #FONT_WIDTHS_HIGH
    lda [FontHead],y
.endif
    sta [Result],y
    inc Work2
    inc Work2

    ;; Returns.
    Done:
    rtl
.endproc

;; InflateTextBuffer: makes the text buffer larger when a font needs it. An error is lost.
;; Out: A = 0, carry = clear
.proc InflateTextBuffer
    ;; The lines of the font.
    NewHeight = $09

    ;; The width of the widest character.
    NewWidth = $0B

    jsr StartCall
    lda NewWidth,s
    sta NewBufferForced
    lda NewHeight,s
    sta NewBufferLines
    jsl FIRMWARE_BANK + GrowTextBuffer
    ldy #4
    jmp EndBusyCall
.endproc

;; Makes the text buffer larger when it has not enough lines or words.
;; In: NewBufferLines = the lines, NewBufferForced = the widest character
.proc GrowTextBuffer
    ;; Not 0 when the buffer is too small.
    HasToGrow = $D2

    ;; The pixels of a line.
    NewBits = $D4

    lda NewBufferForced
    clc
    adc NewBufferForced
    adc NewBufferForced
    adc #36
    inc a
    sta NewBufferForced
    adc MaximumWidth
    asl a
    asl a
    sta NewBits
    lda TextBufferLines
    cmp NewBufferLines
    bmi MoreLines
    sta NewBufferLines
    stz HasToGrow
    bra CheckWords

    ;; It needs more lines.
    MoreLines:
    lda #1
    sta HasToGrow

    ;; The words of a line.
    CheckWords:
    lda NewBits
    lsr a
    lsr a
    lsr a
    lsr a
    sta NewBufferWords
    lda TextBufferWords
    cmp NewBufferWords
    bmi MoreWords
    sta NewBufferWords
    ldx #QUICKDRAW_PAGE_1
    lda <TextBufferForced,x
    sta NewBufferForced
    bra Grow

    ;; It needs more words.
    MoreWords:
    lda #1
    sta HasToGrow
    ldx #QUICKDRAW_PAGE_1
    lda <TextBufferForced,x
    beq NotForced
    cmp NewBufferForced
    bmi Grow
    sta NewBufferForced
    bra Grow

    ;; No program has set the width.
    NotForced:
    stz NewBufferForced

    ;; Makes it larger.
    Grow:
    lda HasToGrow
    beq Done
    jsl SetTextBufferVector

    ;; Returns.
    Done:
    rtl
.endproc

;; GetFontGlobals: gives the font's family, style, size, version, widest character and reach, and in ROM
;; 03 the high word of the offset to its widths.
;; Out: A = 0, carry = clear
.proc GetFontGlobals
    ;; The address for the record.
    Record = $09

    jsr StartCall
    lda Record,s
    sta Result
    lda Record + 2,s
    sta Result + 2
    jsl FontGlobalsSizeVector
    sta Work2
    jsl FIRMWARE_BANK + ReadFontLore
.if ROM_VERSION = 3
    jml FIRMWARE_BANK + ReturnBusy4::PullPage
.else
    ldy #4
    jmp EndBusyCall
.endif
.endproc

;; Finds the character's offset and width, with the text's style and the port's extra widths, through
;; <FindCharacterVector>.
;; In: Character = the character
;; Out: A = the offset in the high byte and the width in the low byte, Y = the character's offset in the tables. For a
;;   fast font in ROM 03, A = the width, Y = the character
.proc FindCharacter
.if ROM_VERSION = 3
    lda FastWidths + 2
    bpl NotFast

    ; <ReadFont> leaves neither of these flags for a fast font, so it is always the character's own width.
    lda FontFlags
    and #FONT_FLAG_FIXED_WIDTH | FONT_FLAG_DIGIT_WIDTH
    beq OwnWidth
    cmp #FONT_FLAG_DIGIT_WIDTH
    bne WidestWidth
    ldy #'0'
    bra GetWidth

    ;; The width of the widest character.
    WidestWidth:
    lda #FAST_FONT_WIDEST
    bra HaveWidth

    ;; The character's own.
    OwnWidth:
    ldy Character

    ;; Reads it from the fast font.
    GetWidth:
    lda [FastWidths],y
    and #$FF

    ;; Adds the port's extra widths, if there are any.
    HaveWidth:
    bit FontFlags
    bmi FastDone
    tax
    lda FastFraction
    clc
    adc CharacterExtra
    sta FastFraction
    txa
    adc CharacterExtra + 2
    ldx Character
    cpx #' '
    bne FastDone
    tax
    lda FastFraction
    clc
    adc SpaceExtra
    sta FastFraction
    txa
    adc SpaceExtra + 2

    ;; Returns.
    FastDone:
    rtl

    ;; The font isn't fast.
    NotFast:
.endif
    lda Character
    jsl CharacterEntryVector
    bit #$FF
    beq Done
    ldx FontFlags
    beq AddExtra
    jsl StyleWidthVector

    ;; Adds the extra widths.
    AddExtra:
    jsl AddExtraWidthVector

    ;; A character without a width gets none.
    Done:
    rtl
.endproc

;; Finds the character's entry in the font's table, or the one of the missing character, through
;; <CharacterEntryVector>.
;; In: A = the character
;; Out: A = the entry, Y = its offset
.proc CharacterEntry
    cmp FirstCharacter
    bmi Missing
    cmp LastCharacter
    bmi HaveCharacter
    beq HaveCharacter

    ;; The font does not have it.
    Missing:
    lda LastCharacter
    inc a

    ;; Gets its entry.
    HaveCharacter:
    sec
    sbc FirstCharacter
    asl a
    tay
    lda [FontWidths],y
    cmp #$FFFF
    bne Done
    ldy MissingIndex
    lda [FontWidths],y

    ;; Returns.
    Done:
    rtl
.endproc

;; Gives the character the width that the port's font flags ask for, through <StyleWidthVector>.
;; In: A = the entry
;; Out: A = the entry with that width
.proc StyleWidth
    tax
    lda FontFlags
    bit #FONT_FLAG_FIXED_WIDTH
    beq CheckDigits
    txa
    and #$FF00

    ; The widest character's width.
    ora FontWidest
    rtl

    ;; Is the width that of the digit 0?
    CheckDigits:
    bit #FONT_FLAG_DIGIT_WIDTH
    beq AsIs
    txa
    and #$FF00

    ; The width of the character 0.
    ora DigitWidth
    rtl

    ;; The font's own width.
    AsIs:
    txa
    rtl
.endproc

;; Adds the width for bold text, and the port's extra widths, through <AddExtraWidthVector>.
;; In: A = the entry
;; Out: A = the entry with the new width
.proc AddExtraWidth
    clc
    adc BoldExtra
    tax

    ; The fractions add up from one character to the next.
    lda WidthFraction
    clc
    adc CharacterExtra
    sta WidthFraction
    txa
    adc CharacterExtra + 2
    ldx Character
    cpx #' '
    bne Done
    tax
    lda WidthFraction
    clc
    adc SpaceExtra
    sta WidthFraction
    txa
    adc SpaceExtra + 2

    ;; Returns.
    Done:
    rtl
.endproc
.endif

;; Gets the next character of the text, through <NextCharacterVector>.
;; Out: carry = set at the end, Character = the character
.proc NextCharacter
    lda Verb
    cmp #TEXT_ZERO_ENDED
    beq ZeroEnded
    lda TextLength
    beq AtEnd
    lda [OutputText]
    and #$FF
    sta Character
    dec TextLength
    inc OutputText
    bne HaveCharacter
    inc OutputText + 2

    ;; There is one.
    HaveCharacter:
    clc
    rtl

    ;; A zero byte ends the text.
    ZeroEnded:
    lda [OutputText]
    and #$FF
    beq AtEnd
    sta Character
    inc OutputText
    bne HaveNext
    inc OutputText + 2

    ;; There is one.
    HaveNext:
    clc
    rtl

    ;; The text is at its end.
    AtEnd:
    sec
    rtl
.endproc

;; Moves the pen over the rest of the text, through <SkipCharactersVector>.
.proc SkipCharacters
    jsl FindCharacterVector
    and #$FF
    clc
    adc PenLeft
    sta PenLeft
    jsl NextCharacterVector
    bcc SkipCharacters
    rtl
.endproc

;; Finds the part of the port that text may change, through <ClipTextVector>.
;; Out: carry = set when there is none, or when the pen is hidden, overflow = set in ROM 03 for text that a fast
;;   font can draw: plain black text on white with 640 pixels a line, and a clip that is a rectangle
.proc ClipText
    ldy #PORT_PEN_HIDDEN
    lda [Port],y
    bmi Nothing
    lda #LOWEST_COORDINATE
    sta DrawTop
    sta DrawLeft
    lda #HIGHEST_COORDINATE
    sta DrawBottom
    sta DrawRight
    jsl ClipDrawBoundsVector
    bcs Done
.if ROM_VERSION = 3
    lda [RegionAData]
    ora [RegionBData]
    cmp #REGION_RECTANGLE_SIZE
    bne ByBuffer
    ldy #PORT_TEXT_MODE
    lda [Port],y
    and #$FFFF - MODE_FORE_COPY
    ldy #PORT_TEXT_COLOR
    ora [Port],y
    ldy #PORT_TEXT_FACE
    ora [Port],y
    bne ByBuffer

    ; The text is black. Is the background white?
    ldy #PORT_TEXT_BACK
    lda [Port],y
    cmp #$FFFF
    beq CheckScreen
    cmp #3
    beq CheckScreen
    cmp #15
    bne ByBuffer

    ;; Has the screen 640 pixels a line?
    CheckScreen:
    lda PortScb
    and #CONTROL_640
    beq ByBuffer
    sep #%01000000
    clc
    rtl

    ;; Needs the text buffer.
    ByBuffer:
    ; This is the ROM. A write there does nothing.
    sta $FF3000
    clv
.endif
    clc
    rtl

    ;; Nothing shows.
    Nothing:
    sec

    ;; Returns.
    Done:
    rtl
.if ROM_VERSION = 3
    ; Nothing gets here.
    bra ByBuffer
.endif
.endproc

;; Cuts the part to what the text buffer has, through <ClipTextBufferVector>.
;; Out: carry = set when nothing shows
.proc ClipTextBuffer
    lda InkLeft
    cmp TextStart
    bmi HaveLeft
    lda TextStart

    ;; The leftmost pixel.
    HaveLeft:
    clc
    adc BufferLeft
    cmp DrawLeft
    bmi HaveLeftEdge
    sta DrawLeft

    ;; The left edge.
    HaveLeftEdge:
    lda #1
    clc
    adc BufferTop
    cmp DrawTop
    bmi HaveTop
    sta DrawTop

    ;; The top.
    HaveTop:
    lda InkRight
    inc a
    cmp TextPlace
    bpl HaveRight
    lda TextPlace

    ;; The rightmost pixel.
    HaveRight:
    clc
    adc BufferLeft
    cmp DrawRight
    bpl HaveRightEdge
    sta DrawRight

    ;; The right edge.
    HaveRightEdge:
    lda DrawLeft
    cmp DrawRight
    bmi HasColumns
    brl Nothing

    ;; The last line.
    HasColumns:
    lda FontHeight
    inc a
    clc
    adc BufferTop
    cmp DrawBottom
    bpl HaveBottom
    sta DrawBottom

    ;; The line below.
    HaveBottom:
    lda DrawTop
    cmp DrawBottom
    bmi Visible
    brl Nothing

    ;; A part shows.
    Visible:
    clc
    rtl

    ;; Nothing shows.
    Nothing:
    sec
    rtl
.endproc

;; Finds the addresses of the first lines in the image and in the text buffer, and the first word and the count of
;; words of a line, through <PlaceTextBufferVector>.
.proc PlaceTextBuffer
    ;; The address of the line in the image.
    ImageLine = $B6

    lda DrawBottom
    dec a
    sec
    sbc DrawTop
    sta LinesLeft
    pea 0
    pea 0
    pei (PortRowBytes)
    lda DrawTop
    sec
    sbc BoundsTop
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    sta Work
    pla
    sta Work + 2
    lda PortImage
    clc
    adc Work
    sta ImageLine
    lda PortImage + 2
    adc Work + 2
    sta ImageLine + 2
    pea 0
    pea 0
    pei (BufferRowBytes)
    lda DrawTop
    sec
    sbc BufferTop
    dec a
    pha
    ldx #TOOL_MULTIPLY
    jsl ToolDispatcher
    pla
    sta Work
    pla
    sta Work + 2
    lda BufferData
    clc
    adc Work
    sta BufferLine
    lda BufferData + 2
    adc Work + 2
    sta BufferLine + 2
    lda DrawLeft
    sec
    sbc BoundsLeft
    lsr a
    bit PortScb - 1
    bmi Wide
    and #$FFF8
    bra HaveOffset

    ;; A pixel has two bits.
    Wide:
    lsr a
    and #$FFFC

    ;; The words of the text buffer have a pixel in each bit.
    HaveOffset:
    sta ImageFirst
    lda DrawLeft
    sec
    sbc BufferLeft
    lsr a
    lsr a
    lsr a
    lsr a
    sta Work
    asl a
    sta BufferFirst
    lda DrawRight
    dec a
    sec
    sbc BufferLeft
    lsr a
    lsr a
    lsr a
    lsr a
    sec
    sbc Work
    sta BufferWords
    rtl
.endproc

;; Gets all that text needs of the port's font, through <ReadFontVector>. In ROM 03, A is $FFFF for a caller that can
;; draw with a fast font, and 0 for one that needs the font itself.
.proc ReadFont
.if ROM_VERSION = 3
    tax
.endif
    phb
    ldy #PORT_FONT + 2
    lda [Port],y
.if ROM_VERSION = 3
    bmi FontIsFast
    brl NotFast

    ;; The port has a fast font.
    FontIsFast:
    cpx #$FFFF
    bne ReadWhole
    jsl FIRMWARE_BANK + ReadPortFastFont

    ;; Has the fast font. Do the port's extra widths and flags allow it?
    CheckExtras:
    ldy #PORT_SPACE_EXTRA
    lda [Port],y
    sta SpaceExtra
    iny
    iny
    lda [Port],y
    sta SpaceExtra + 2
    ldy #PORT_CHARACTER_EXTRA
    lda [Port],y
    sta CharacterExtra
    iny
    iny
    lda [Port],y
    sta CharacterExtra + 2
    ldy #PORT_TEXT_MODE
    lda [Port],y
    sta FastMode
    ldy #PORT_FONT_FLAGS
    lda [Port],y
    and #FONT_FLAG_FIXED_WIDTH | FONT_FLAG_DIGIT_WIDTH
    sta FontFlags
    ora CharacterExtra
    ora CharacterExtra + 2
    ora SpaceExtra
    ora SpaceExtra + 2
    bne HasExtras
    lda #FONT_NOTHING_EXTRA | FONT_FAST
    sta FontFlags
    plb
    rtl

    ;; Fractions of a pixel for each character, and less than 4 pixels for a space, are all right.
    HasExtras:
    lda FontFlags
    bne GiveUp
    lda CharacterExtra + 2
    bne GiveUp
    lda SpaceExtra + 2
    cmp #4
    bcs GiveUp
    lda #FONT_FAST
    sta FontFlags
    lda #$8000
    sta FastFraction
    plb
    rtl

    ;; Takes the font as it is in the ROM or in the port.
    GiveUp:
    ldy #PORT_FONT + 2
    lda [Port],y
    bmi ReadWhole
    brl HaveHighWord

    ;; The fast font has the handle of the font in the ROM.
    ReadWhole:
    sta Work + 2
    ldy #PORT_FONT
    lda [Port],y
    sta Work
    lda [Work]
    sta FontHead
    ldy #2
    lda [Work],y
    sta FontHead + 2
    ldy #FONT_IN_ROM
    lda [FontHead],y
    sta Work
    ldy #FONT_IN_ROM + 2
    lda [FontHead],y
    sta Work + 2
    bra HaveHandle

    ;; The port has the ROM's font. Is there a fast one?
    TryFast:
    ldx #QUICKDRAW_PAGE_2
    lda <FastFontHandle,x
    ora <FastFontHandle + 2,x
    bne HasFast
    ldy #PORT_FONT + 2
    lda [Port],y
    bra HaveHighWord

    ;; There is.
    HasFast:
    lda <FastFontHandle,x
    sta FastWidths
    lda <FastFontHandle + 2,x
    sta FastWidths + 2
    jsl FIRMWARE_BANK + ReadFastFont
    brl CheckExtras

    ;; The port has another font, or the ROM's.
    NotFast:
    cpx #$FFFF
    bne HaveHighWord
    cmp #SystemFontPointer >> 16
    bne HaveHighWord
    sta Work + 2
    dey
    dey
    lda [Port],y
    cmp #SystemFontPointer & $FFFF
    bne HaveLowWord
    brl TryFast

    ;; Has the high word of the handle.
    HaveHighWord:
.endif
.if ROM_VERSION = 0
    tax
.else
    sta Work + 2
.endif
    dey
    dey
    lda [Port],y
.if ROM_VERSION = 3

    ;; Has the low word.
    HaveLowWord:
.endif
.if ROM_VERSION = 0
    jsr LockHandle
    sta FontHead
    stx FontHead + 2
.else
    sta Work
.if ROM_VERSION = 3

    ;; Reads the handle.
    HaveHandle:
.endif
    lda [Work]
    sta FontHead
    ldy #2
    lda [Work],y
    sta FontHead + 2
.endif
    lda [FontHead]
    asl a
    clc
    adc FontHead
    sta FontData
    lda FontHead + 2
.if ROM_VERSION = 3
    bcc HaveDataBank
    inc a

    ;; Has the bank of the second part.
    HaveDataBank:
.else
    adc #0
.endif
    sta FontData + 2
    sta FontBits + 2
    sta FontWidths + 2
.if ROM_VERSION = 0
    txa
    xba
    pha
.else
    pei (FontHead + 1)
.endif
    plb
    plb
    ldx FontData
    lda a:FONT_FIRST,x
    sta FirstCharacter
    lda a:FONT_LAST,x
    sta LastCharacter
    inc a
    sec
    sbc FirstCharacter
    asl a
    sta MissingIndex
    lda a:FONT_WIDEST,x
    sta FontWidest
    lda a:FONT_KERN,x
    sta FontKern
.if ROM_VERSION = 0
    lda a:FONT_BOX_WIDTH,x
.else
    lda #FONT_VERSION_WITH_REACH - 1
    ldy #FONT_VERSION
    cmp [FontHead],y
    bpl OlderVersion
    ldy #FONT_REACH
    lda [FontHead],y
    sta CharacterReach
    bra HaveReach

    ;; The font has no reach: takes the larger one of the widest character and the font's box.
    OlderVersion:
    ldy #FONT_WIDEST
    lda [FontData],y
    ldy #FONT_BOX_WIDTH
    cmp [FontData],y
    bpl HaveWidest
    lda [FontData],y

    ;; Adds the reach to the left.
    HaveWidest:
    clc
    adc FontKern
.endif

    ;; Keeps it.
    HaveReach:
    sta CharacterReach
.if ROM_VERSION = 3
    ldy #FONT_VERSION
    lda [FontHead],y
    cmp #FONT_VERSION_LARGE
    bpl HasHighWord
    stz FontHasHighWord
    bra GetSizes

    ;; The offset to the widths has a high word.
    HasHighWord:
    lda #1
    sta FontHasHighWord
    ldy #FONT_WIDTHS_HIGH
    lda [FontHead],y
    sta FontWidths + 2

    ;; Gets the sizes.
    GetSizes:
.endif
    lda a:FONT_BOX_HEIGHT,x
    sta FontHeight
    lda a:FONT_ASCENT,x
    sta FontAscent
    lda a:FONT_DESCENT,x
    sta FontDescent
    lda a:FONT_LEADING,x
    sta FontLeading
    lda a:FONT_WIDTHS,x
    asl a
.if ROM_VERSION = 3
    sta Work
    lda FontHasHighWord
    beq HaveOffset

    ; Carry is the bit from the low word.
    lda FontWidths + 2
    rol a
    clc
    adc FontData + 2
    sta FontWidths + 2

    ;; Has the offset.
    HaveOffset:
    lda Work
.endif
    clc
    adc #FONT_WIDTHS
    bcc SameBank
    inc FontWidths + 2

    ;; The place of the table of offsets and widths, whose offset is in words from its own place.
    SameBank:
    clc
    adc FontData
    bcc HaveBank
    inc FontWidths + 2

    ;; The table of places ends where the widths start.
    HaveBank:
    sta FontWidths
    lda FontWidths + 2
    sta FontPlaces + 2
    lda MissingIndex
    clc
    adc #4
    sta Work
    lda FontWidths
    sec
    sbc Work
    sta FontPlaces
    bcs HavePlaces
    dec FontPlaces + 2

    ;; The font's image follows its head.
    HavePlaces:
    lda #FONT_IMAGE
    clc
    adc FontData
    sta FontBits
    bcc HaveBits
    inc FontBits + 2

    ;; The bytes of a line of the image.
    HaveBits:
    lda a:FONT_ROW_WORDS,x
    asl a
    sta FontRowBytes
    ldy #FONT_STYLE
    lda [FontHead],y
    eor #$FFFF
    ldy #PORT_TEXT_FACE
    and [Port],y
    sta Style
    stz BoldExtra
    bit #STYLE_BOLD
    beq HaveStyle
    inc BoldExtra

    ;; The styles that the font does not have itself.
    HaveStyle:
    ldy #PORT_SPACE_EXTRA
    lda [Port],y
    sta SpaceExtra
    iny
    iny
    lda [Port],y
    sta SpaceExtra + 2
    ldy #PORT_CHARACTER_EXTRA
    lda [Port],y
    sta CharacterExtra
    iny
    iny
    lda [Port],y
    sta CharacterExtra + 2
    ldy #PORT_FONT_FLAGS
    lda [Port],y
    sta FontFlags

    ; A half of a pixel, to round.
    lda #$8000
    sta WidthFraction
.if ROM_VERSION != 0
    lda FontFlags
    and #FONT_FLAG_DIGIT_WIDTH
    beq Done
    lda #'0'
    jsl CharacterEntryVector
    and #$FF
    sta DigitWidth
.endif

    ;; Gives the caller its data bank back.
    Done:
    plb
    rtl
.endproc
