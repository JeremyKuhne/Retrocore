; retrocore: style=strict
;; <LETextBox2>, which draws text in a rectangle, breaks its lines between words, and takes changes of the font, the
;; colors and the margins from the text.

;; LETextBox2: draws text in a rectangle, with a new line where a word doesn't fit and after each Return.
;;
;; The parameters go to the direct page, and the caller's direct page and the return addresses too. All resources are
;; freed at the end, from the last to the first.
;;
;; Two bugs of Apple's: for an empty rectangle, what is in X from the port's pointer goes back as an error, and after
;; an error of <TOOL_NEW_HANDLE> the room for the handle stays on the stack, so the port gets wrong fields.
;; Out: A = the error or 0, carry = set for an error in A
.proc LETextBox2
    phd
    tcd
    pla
    sta BoxKeptPage
    pla
    sta BoxReturnAddresses
    pla
    sta BoxReturnAddresses + 2
    pla
    sta BoxReturnAddresses + 4
    pla
    sta BoxJustification
    pla
    sta BoxRectangle
    pla
    sta BoxRectangle + 2
    pla

    ; The data bank is the port's while its fields are kept.
    sta BoxLength
    pla
    sta BoxText
    pla
    sta BoxText + 2
    phb
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    lda 2,s
    pha
    plb
    plb
    plx
    pla
    ldy #PORT_FONT_BYTES - 2

    ;; Keeps the port's font, the text's fields and the colors on the stack.
    KeepPort:
    lda a:PORT_FONT,x
    pha
    inx
    inx
    dey
    dey
    bpl KeepPort
    lda [BoxRectangle]
    ldy #RECTANGLE_BOTTOM
    cmp [BoxRectangle],y
    bpl NothingToDraw
    ldy #RECTANGLE_LEFT
    lda [BoxRectangle],y
    ldy #RECTANGLE_RIGHT
    cmp [BoxRectangle],y
    bmi MakeState

    ;; The rectangle is empty. X isn't 0 here.
    NothingToDraw:
    brl RestorePort

    ;; The block for the state, locked.
    MakeState:
    pea 0
    pea 0
    pea 0
    pea BOX_SIZE
    lda Owner
    pha
    pea ATTRIBUTES_LOCKED_FIXED
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc KeepClip
    pha
    brl TakeError

    ;; A region for the port's clip region.
    KeepClip:
    pla
    sta BoxStateHandle
    pla
    sta BoxStateHandle + 2
    lda BoxStateHandle + 2
    pha
    lda BoxStateHandle
    pha
    jsr DerefHandle
    pla
    sta BoxState
    pla
    sta BoxState + 2
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    pla
    sta BoxKeptClip
    pla
    sta BoxKeptClip + 2
    bcc TakeClip
    pha
    brl FreeState

    ;; Gets the clip region.
    TakeClip:
    lda BoxKeptClip + 2
    pha
    lda BoxKeptClip
    pha
    ldx #TOOL_GET_CLIP
    jsl ToolDispatcher
    bcc MakeRegion
    pha
    brl FreeKeptClip

    ;; A region for the rectangle.
    MakeRegion:
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    pla
    sta BoxRegion
    pla
    sta BoxRegion + 2
    bcc SetRegion
    pha
    brl FreeKeptClip

    ;; Has it be the rectangle.
    SetRegion:
    lda BoxRegion + 2
    pha
    lda BoxRegion
    pha
    lda BoxRectangle + 2
    pha
    lda BoxRectangle
    pha
    ldx #TOOL_RECT_RGN
    jsl ToolDispatcher
    bcc MakeClip
    pha
    brl FreeRegion

    ;; A region for what both have.
    MakeClip:
    pea 0
    pea 0
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    pla
    sta BoxClip
    pla
    sta BoxClip + 2
    bcc Intersect
    pha
    brl FreeRegion

    ;; The part of the rectangle in the clip region.
    Intersect:
    lda BoxKeptClip + 2
    pha
    lda BoxKeptClip
    pha
    lda BoxRegion + 2
    pha
    lda BoxRegion
    pha
    lda BoxClip + 2
    pha
    lda BoxClip
    pha
    ldx #TOOL_SECT_RGN
    jsl ToolDispatcher
    bcc SetClip
    pha
    brl FreeClip

    ;; Clips to it.
    SetClip:
    lda BoxClip + 2
    pha
    lda BoxClip
    pha
    ldx #TOOL_SET_CLIP
    jsl ToolDispatcher
    bcc Erase
    pha
    brl FreeClip

    ;; Erases the rectangle, and has the base line be the font's descent above the top. A block gets the font's
    ;; globals.
    Erase:
    lda BoxRectangle + 2
    pha
    lda BoxRectangle
    pha
    ldx #TOOL_ERASE_RECT
    jsl ToolDispatcher
    tdc
    clc
    adc #BoxFontInfo
    stz BoxFontInfoPointer + 2
    sta BoxFontInfoPointer
    lda BoxFontInfoPointer + 2
    pha
    lda BoxFontInfoPointer
    pha
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    ldy #RECTANGLE_LEFT
    lda [BoxRectangle],y
    pha
    lda [BoxRectangle]
    ldy #FONT_INFO_DESCENT
    sec
    sbc [BoxFontInfoPointer],y
    sta BoxLine
    pha
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    stz BoxLineLength
    lda #1
    sta BoxReturn
    pea 0
    pea 0
    pea 0
    pea 0
    ldx #TOOL_GET_FG_SIZE
    jsl ToolDispatcher
    lda Owner
    pha
    pea 0
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc StartState
    pha
    brl RestoreClip

    ;; The state: the font, the colors, and no margins or extra lines.
    StartState:
    pla
    sta BoxFontGlobalsHandle
    pla
    sta BoxFontGlobalsHandle + 2
    lda BoxFontGlobalsHandle + 2
    pha
    lda BoxFontGlobalsHandle
    pha
    jsr DerefHandle
    pla
    sta BoxFontGlobals
    pla
    sta BoxFontGlobals + 2
    lda BoxFontGlobals + 2
    pha
    lda BoxFontGlobals
    pha
    ldx #TOOL_GET_FONT_GLOBALS
    jsl ToolDispatcher
    lda [BoxFontGlobals]
    ldy #BOX_FONT_FAMILY
    sta [BoxState],y
    ldy #BOX_OLD_FAMILY
    sta [BoxState],y
    ldy #FONT_GLOBALS_SIZE
    lda [BoxFontGlobals],y
    and #$FF
    xba
    pha
    ldy #FONT_GLOBALS_STYLE
    lda [BoxFontGlobals],y
    and #$FF
    ora 1,s
    plx
    ldy #BOX_FONT_STYLE
    sta [BoxState],y
    ldy #BOX_OLD_STYLE
    sta [BoxState],y
    pha
    ldx #TOOL_GET_BACK_COLOR
    jsl ToolDispatcher
    ldy #BOX_OLD_BACKGROUND
    pla
    sta [BoxState],y
    pha
    ldx #TOOL_GET_FORE_COLOR
    jsl ToolDispatcher
    ldy #BOX_OLD_TEXT_COLOR
    pla
    sta [BoxState],y
    lda #0
    ldy #BOX_LEFT_MARGIN
    sta [BoxState],y
    ldy #BOX_RIGHT_MARGIN
    sta [BoxState],y
    ldy #BOX_MEASURES
    sta [BoxState],y
    ldy #BOX_EXTRA_LINES
    sta [BoxState],y
    stz BoxDoneBefore
    stz BoxDone
    stz BoxHighest
    jsr SetWidth

    ;; Measures a line, and draws it.
    NextLine:
    jsl FIRMWARE_BANK + StartLine
    jsl FIRMWARE_BANK + MeasureLine
    ldy #BOX_MEASURES
    lda [BoxState],y
    bne Draw
    jsr GoToLine

    ;; Draws the line.
    Draw:
    jsl FIRMWARE_BANK + DrawLine
    lda BoxReturn
    beq CheckEnd
    lda #1
    jsr TakeCharacters

    ;; Goes on until the text ends, or a line is below the rectangle.
    CheckEnd:
    lda BoxTextEnded
    bne CheckMeasured
    ldy #RECTANGLE_BOTTOM
    lda [BoxRectangle],y
    cmp BoxLine
    bmi CheckMeasured
    lda BoxLength
    bne NextLine

    ;; The lines were only measured: goes back to where that started.
    CheckMeasured:
    ldy #BOX_MEASURES
    lda [BoxState],y
    beq Finish
    lda BoxKeptText
    sta BoxText
    lda BoxKeptLength
    sta BoxLength
    bra NextLine

    ;; Puts the font and the colors back.
    Finish:
    jsr RestoreText
    pea 0
    lda BoxFontGlobalsHandle + 2
    pha
    lda BoxFontGlobalsHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Puts the clip region back.
    RestoreClip:
    lda BoxKeptClip + 2
    pha
    lda BoxKeptClip
    pha
    ldx #TOOL_SET_CLIP
    jsl ToolDispatcher

    ;; Frees the region of what both have.
    FreeClip:
    lda BoxClip + 2
    pha
    lda BoxClip
    pha
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher

    ;; Frees the rectangle's region.
    FreeRegion:
    lda BoxRegion + 2
    pha
    lda BoxRegion
    pha
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher

    ;; Frees the region of the port's clip region.
    FreeKeptClip:
    lda BoxKeptClip + 2
    pha
    lda BoxKeptClip
    pha
    ldx #TOOL_DISPOSE_RGN
    jsl ToolDispatcher

    ;; Frees the state.
    FreeState:
    lda BoxStateHandle + 2
    pha
    lda BoxStateHandle
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; The error, or 0.
    TakeError:
    plx

    ;; Puts the port's fields back.
    RestorePort:
    stx BoxValue
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    lda 2,s
    pha
    plb
    plb
    plx
    pla
    ldy #PORT_FONT_BYTES - 2

    ;; The next word, from the last one on.
    RestoreWord:
    pla
    sta a:PORT_TEXT_BACK,x
    dex
    dex
    dey
    dey
    bpl RestoreWord
    plb
    ldx BoxValue
    lda BoxReturnAddresses + 4
    pha
    lda BoxReturnAddresses + 2
    pha
    lda BoxReturnAddresses
    pha
    lda BoxKeptPage
    tcd
    txa
    cmp #1
    rtl
.endproc

;; Out: A = the place of the character that is read next
.proc CurrentPlace
    lda BoxLineLength
    clc
    adc BoxAhead
    rts
.endproc

;; Takes a handle from the stack, under the return address, and pushes the pointer to its block.
.proc DerefHandle
    pla
    sta BoxValue
    pla
    sta BoxHandle
    pla
    sta BoxHandle + 2
    ldy #2
    lda [BoxHandle],y
    pha
    lda [BoxHandle]
    pha
    lda BoxValue
    pha
    rts
.endproc

;; Clears what is known of the line.
.proc StartLine
    ldy #FONT_INFO_LEADING
    lda [BoxFontInfoPointer],y
    sta BoxLeading
    stz BoxAhead
    stz BoxSpaces
    stz BoxTabs
    stz BoxTextWidth
    stz BoxNewSpaces
    stz BoxLineLength
    stz BoxHeight
    stz BoxChanges
    stz BoxPending
    stz BoxFontChanged
    rtl
.endproc

;; Has the width of a line be the rectangle's, without the margins.
.proc SetWidth
    ldy #RECTANGLE_RIGHT
    lda [BoxRectangle],y
    ldy #RECTANGLE_LEFT
    sec
    sbc [BoxRectangle],y
    ldy #BOX_LEFT_MARGIN
    sec
    sbc [BoxState],y
    ldy #BOX_RIGHT_MARGIN
    sec
    sbc [BoxState],y
    sta BoxWidth
    rts
.endproc

;; Goes on in the text.
;; In: A = the number of characters
.proc TakeCharacters
    sta BoxValue
    lda BoxDone
    sta BoxDoneBefore
    clc
    adc BoxValue
    sta BoxDone
    lda BoxValue
    clc
    adc BoxText
    sta BoxText
    lda BoxText + 2
    adc #0
    sta BoxText + 2
    lda BoxLength
    sec
    sbc BoxValue
    sta BoxLength
    rts
.endproc

;; Finds how many characters go in the next line, and how wide they are.
;;
;; The spaces before the line's first word go away, but not where a paragraph starts and the text is at the left side
;; or at both sides.
.proc MeasureLine
    jsr UpdateHeight
    inc BoxFirstWord
    stz BoxLineEnded
    stz BoxTextEnded
    inc BoxAtStart
    jsr SkipSpaces
    lda BoxReturn
    beq DropSpaces
    lda BoxJustification
    beq NextWord
    cmp #JUSTIFY_FILL
    beq NextWord

    ;; Goes over what was read so far.
    DropSpaces:
    jsr CurrentPlace
    jsr TakeCharacters
    stz BoxLineLength
    stz BoxAhead
    stz BoxTabs
    stz BoxNewSpaces

    ;; Adds a word, with the spaces before it. A first word that is too wide gets shorter.
    NextWord:
    stz BoxAtStart
    jsr SkipSpaces
    jsr ReadWord
    jsr AddWord
    lda BoxTextEnded
    bne Exit
    lda BoxLineEnded
    beq CheckReturn
    stz BoxTextEnded
    lda BoxFirstWord
    beq CheckReturn
    jsr ShortenWord

    ;; Does a Return follow?
    CheckReturn:
    ldy BoxLineLength
    lda [BoxText],y
    and #$00FF
    cmp #KEY_RETURN
    bne GoOn
    inc BoxReturn
    rtl

    ;; It doesn't: goes on until the line is full.
    GoOn:
    stz BoxReturn
    lda BoxLineEnded
    bne Exit
    lda BoxReturn
    bne Exit
    bra NextWord

    ;; Returns.
    Exit:
    rtl
.endproc

;; Draws the line, after the space that its justification has before the text. The space for both sides goes to the
;; spaces in the line, but not in the last line of a paragraph.
.proc DrawLine
    lda BoxJustification
    beq Draw
    bmi RightSide
    cmp #JUSTIFY_FILL
    bne Middle
    lda BoxReturn
    ora BoxTextEnded
    bne Draw
    lda BoxSpaces
    bne Fill
    inc BoxSpaces

    ;; How much wider each space is to be.
    Fill:
    pea 0
    pea 0
    lda BoxWidth
    sec
    sbc BoxTextWidth
    pha
    lda BoxSpaces
    pha
    ldx #TOOL_FIX_RATIO
    jsl ToolDispatcher
    ldx #TOOL_SET_SPACE_EXTRA
    jsl ToolDispatcher
    bra Draw

    ;; Half of the space goes before the text.
    Middle:
    lda BoxWidth
    sec
    sbc BoxTextWidth
    lsr a
    pha
    pea 0
    ldx #TOOL_MOVE
    jsl ToolDispatcher
    bra Draw

    ;; All of it does.
    RightSide:
    lda BoxWidth
    sec
    sbc BoxTextWidth
    pha
    pea 0
    ldx #TOOL_MOVE
    jsl ToolDispatcher

    ;; Draws the characters.
    Draw:
    jsr DrawParts
    pea 0
    pea 0
    ldx #TOOL_SET_SPACE_EXTRA
    jsl ToolDispatcher
    rtl
.endproc

;; Draws the characters of the line, and does the changes between them.
.proc DrawParts
    stz BoxAhead
    lda BoxChanges
    beq Whole
    jsr DoPendingChanges

    ;; Looks for the next change.
    Next:
    lda BoxLineLength
    cmp BoxAhead
    beq Last
    bmi Last
    lda BoxAhead
    jsr ReadCharacter
    cmp #TEXT_CHANGE
    bne Ahead
    jsr DrawPart
    lda BoxAhead
    jsr TakeCharacters
    lda BoxLineLength
    sec
    sbc BoxAhead
    sta BoxLineLength
    lda #1
    sta BoxAhead
    jsr ReadCharacter
    inc BoxAhead
    lda BoxAhead
    jsr ReadValue
    sta BoxValue
    jsr DoChange
    bra Next

    ;; The next character.
    Ahead:
    inc BoxAhead
    bra Next

    ;; There are no changes in the line.
    Whole:
    lda BoxLineLength
    sta BoxAhead

    ;; Draws what is after the last change.
    Last:
    jsr DrawPart
    lda BoxAhead
    jsr TakeCharacters
    rts
.endproc

;; Does a change while a line is drawn. The changes of the justification, the margins and the lines have been done
;; when the line was measured.
.proc DoChange
    lda BoxCharacter
    cmp #'S'
    bne FontChange
    lda BoxValue
    pha
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    ldy #BOX_FONT_STYLE
    lda [BoxState],y
    and #$FF00
    ora BoxValue
    sta [BoxState],y
    jsr UpdateHeight
    bra Finish

    ;; The font: its family, and its style and size.
    FontChange:
    cmp #'F'
    bne TextColor
    lda #1
    sta BoxFontChanged
    inc BoxAhead
    inc BoxAhead
    lda BoxAhead
    jsr ReadValue
    ldy #BOX_FONT_STYLE
    sta [BoxState],y
    jsr InstallBoxFont
    lda BoxValue

    ; The value is the family, and the style and size are stored before it.
    ldy #BOX_FONT_FAMILY
    sta [BoxState],y
    jsr UpdateHeight
    lda #CHANGE_FONT_SIZE
    jsr SkipCharacters
    rts

    ;; The text's color.
    TextColor:
    cmp #'C'
    bne Background
    lda BoxValue
    pha
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    bra Finish

    ;; The background's color.
    Background:
    cmp #'B'
    bne Others
    lda BoxValue
    pha
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    bra Finish

    ;; The other letters.
    Others:
    cmp #'J'
    beq Finish
    cmp #'Q'
    beq Finish
    cmp #'X'
    beq Finish
    cmp #'L'
    beq Finish
    cmp #'M'
    beq Finish
    jsr DoNothing

    ;; Goes over the change.
    Finish:
    lda #CHANGE_SIZE
    jsr SkipCharacters
    rts
.endproc

;; Goes on in the text and in the line.
;; In: A = the number of characters
.proc SkipCharacters
    sta BoxValue
    jsr TakeCharacters
    lda BoxLineLength
    sec
    sbc BoxValue
    sta BoxLineLength
    stz BoxAhead
    rts
.endproc

;; Sets the font or the style of the state again, which a change further on in the line has changed while it was
;; measured.
.proc DoPendingChanges
    lda BoxPending
    beq Exit
    lsr BoxPending
    bcc FontChange
    ldy #BOX_FONT_STYLE
    lda [BoxState],y
    and #$FF
    pha
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    lda BoxPending
    beq Exit

    ;; The font.
    FontChange:
    lsr BoxPending
    bcc Exit
    ldy #BOX_FONT_FAMILY
    lda [BoxState],y
    sta BoxValue
    ldy #BOX_FONT_STYLE
    lda [BoxState],y
    jsr InstallBoxFont

    ;; Returns.
    Exit:
    rts
.endproc

;; Draws <BoxAhead> characters, unless the lines are only measured.
.proc DrawPart
    ldy #BOX_MEASURES
    lda [BoxState],y
    bne Exit
    lda BoxText + 2
    pha
    lda BoxText
    pha
    lda BoxAhead
    pha
    ldx #TOOL_DRAW_TEXT
    jsl ToolDispatcher

    ;; Returns.
    Exit:
    rts
.endproc

;; Moves the pen to the start of the next line. After lines that were only measured, it goes down by the highest of
;; them.
.proc GoToLine
    ldy #RECTANGLE_LEFT
    lda [BoxRectangle],y
    ldy #BOX_LEFT_MARGIN
    clc
    adc [BoxState],y
    pha
    lda BoxHighest
    beq OwnHeight
    clc
    adc BoxLine
    bra MoveNow

    ;; Goes down by the line's height.
    OwnHeight:
    lda BoxLine
    clc
    adc BoxHeight

    ;; Without the leading of the text's font, and with the leading of the font at the start and the extra lines.
    MoveNow:
    ldy #FONT_INFO_LEADING
    sec
    sbc [BoxFontInfoPointer],y
    clc
    adc BoxLeading
    ldy #BOX_EXTRA_LINES
    clc
    adc [BoxState],y
    sta BoxLine
    pha
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    rts
.endproc

;; Reads the spaces and the tabs before a word.
.proc SkipSpaces
    jsr ReadPastChanges
    lda BoxTextEnded
    bne Exit
    lda BoxCharacter
    cmp #' '
    bne CheckTab
    inc BoxNewSpaces
    inc BoxAhead
    bra SkipSpaces

    ;; A tab isn't counted as a space.
    CheckTab:
    cmp #KEY_TAB
    bne Exit
    inc BoxTabs
    inc BoxAhead
    bra SkipSpaces

    ;; Returns.
    Exit:
    rts
.endproc

;; Reads a word, up to a space, a tab, a Return or the end of the line. The changes in it are done.
.proc ReadWord
    jsr ReadPastChanges
    lda BoxTextEnded
    bne Exit
    lda BoxCharacter
    cmp #' '
    beq Exit
    bpl Ahead
    cmp #KEY_TAB
    beq Exit
    cmp #KEY_RETURN
    beq EndLine
    cmp #TEXT_CHANGE
    beq EndLine

    ;; The next character.
    Ahead:
    inc BoxAhead
    bra ReadWord

    ;; A Return ends the word, and so does a change where the part before it doesn't fit.
    EndLine:
    inc BoxLineEnded

    ;; Returns.
    Exit:
    rts
.endproc

;; Reads the next character, and does the changes before it, as far as they matter while a line is measured. At the
;; start of a line they go to the state too.
.proc ReadPastChanges
    jsr ReadNext
    lda BoxTextEnded
    bne Exit
    lda BoxCharacter
    cmp #TEXT_CHANGE
    bne Exit
    inc BoxChanges
    jsr AddWord
    lda BoxLineEnded
    bne Exit
    inc BoxAhead
    jsr CurrentPlace
    jsr ReadCharacter
    inc BoxAhead
    jsr CurrentPlace
    jsr ReadValue
    sta BoxValue
    lda BoxCharacter
    cmp #'S'
    bne FontChange
    lda BoxValue
    pha
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    lda BoxAtStart
    beq StyleLater
    ldy #BOX_FONT_STYLE
    lda [BoxState],y
    and #$FF00
    ora BoxValue
    sta [BoxState],y
    brl SkipChange

    ;; In the line: the style is to be set again before the line is drawn.
    StyleLater:
    lda BoxPending
    ora #1
    sta BoxPending
    brl SkipChange

    ;; Returns.
    Exit:
    rts

    ;; The font.
    FontChange:
    cmp #'F'
    bne TextColor
    inc BoxAhead
    inc BoxAhead
    jsr CurrentPlace
    jsr ReadValue
    ldx BoxAtStart
    beq InstallFont
    ldy #BOX_FONT_STYLE
    sta [BoxState],y

    ;; Has the font be the port's.
    InstallFont:
    jsr InstallBoxFont
    lda BoxAtStart
    beq FontLater
    lda BoxValue
    ldy #BOX_FONT_FAMILY
    sta [BoxState],y
    brl SkipChange

    ;; In the line: the font is to be set again before the line is drawn.
    FontLater:
    lda BoxPending
    ora #2
    sta BoxPending
    bra SkipChange

    ;; The text's color.
    TextColor:
    cmp #'C'
    bne Measures
    lda BoxAtStart
    beq SkipChange
    lda BoxValue
    pha
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    bra SkipChange

    ;; Q, which the documents don't have: starts or ends the lines that are only measured.
    Measures:
    cmp #'Q'
    bne Background
    jsr SwitchMeasuring
    bra SkipChange

    ;; The background's color.
    Background:
    cmp #'B'
    bne ExtraLines
    lda BoxAtStart
    beq SkipChange
    lda BoxValue
    pha
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    bra SkipChange

    ;; The lines to add.
    ExtraLines:
    cmp #'X'
    bne LeftMargin
    ldy #BOX_EXTRA_LINES
    lda BoxValue
    sta [BoxState],y
    bra SkipChange

    ;; The left margin.
    LeftMargin:
    cmp #'L'
    bne RightMargin
    ldy #BOX_LEFT_MARGIN
    lda BoxValue
    sta [BoxState],y
    jsr SetWidth
    bra SkipChange

    ;; The right margin.
    RightMargin:
    cmp #'M'
    bne Justification
    ldy #BOX_RIGHT_MARGIN
    lda BoxValue
    sta [BoxState],y
    jsr SetWidth
    bra SkipChange

    ;; The justification.
    Justification:
    cmp #'J'
    bne Unknown
    lda BoxValue
    sta BoxJustification
    bra SkipChange

    ;; R, which the documents don't have, does nothing.
    Unknown:
    cmp #'R'
    bne SkipChange
    jsr DoNothing
    bra SkipChange

    ;; Goes over the change.
    SkipChange:
    jsr SkipChangeValue
    brl ReadPastChanges
.endproc

;; Does the change Q: a value that isn't 0 starts measuring lines without drawing them, or ends it if it had started.
;; The value 0 ends it and goes back to where it started, as the end of the text.
.proc SwitchMeasuring
    lda BoxValue
    beq End
    ldy #BOX_MEASURES
    lda [BoxState],y
    beq Start
    lda #0
    sta [BoxState],y
    bra Exit

    ;; Starts: keeps the place in the text.
    Start:
    lda #1
    sta [BoxState],y
    stz BoxHighest
    lda BoxText
    sta BoxKeptText
    lda BoxLength
    sta BoxKeptLength
    bra Exit

    ;; Ends.
    End:
    ldy #BOX_MEASURES
    lda [BoxState],y
    bne GoBack
    stz BoxHighest
    bra Exit

    ;; Goes back to the place.
    GoBack:
    lda #0
    sta [BoxState],y
    inc BoxTextEnded
    lda BoxKeptText
    sta BoxText
    lda BoxKeptLength
    sta BoxLength

    ;; Returns.
    Exit:
    rts
.endproc

;; Goes over the value of a change while a line is measured.
.proc SkipChangeValue
    inc BoxAhead
    inc BoxAhead
    jsr CurrentPlace
    sta BoxLineLength
    stz BoxAhead
    rts
.endproc

;; Reads the next character, or finds the end of the text.
;; Out: A = the character
.proc ReadNext
    jsr CurrentPlace
    sta BoxPlace
    cmp BoxLength
    bpl Ended
    jsr ReadCharacter
    bra Exit

    ;; The text has ended.
    Ended:
    inc BoxTextEnded

    ;; Returns.
    Exit:
    rts
.endproc

;; Reads a character.
;; In: A = its place
;; Out: A = the character
.proc ReadCharacter
    tay
    lda [BoxText],y
    and #$FF
    sta BoxCharacter
    rts
.endproc

;; Returns.
.proc DoNothing
    rts
.endproc

;; Has the line be as high as the port's font needs, if it is higher than the line.
.proc UpdateHeight
    jsr FontHeight
    cmp BoxHeight
    bcc Exit
    sta BoxHeight
    ldy #BOX_MEASURES
    lda [BoxState],y
    beq Exit
    lda BoxHeight
    cmp BoxHighest
    bcc Exit
    sta BoxHighest

    ;; Returns.
    Exit:
    rts
.endproc

;; Finds the height of a line in the port's font.
;; Out: A = the lines above and below the base line, and the leading
.proc FontHeight
    tdc
    clc
    adc #BoxFontInfo
    stz BoxFontInfoPointer + 2
    sta BoxFontInfoPointer
    lda BoxFontInfoPointer + 2
    pha
    lda BoxFontInfoPointer
    pha
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher
    lda [BoxFontInfoPointer]
    ldy #FONT_INFO_LEADING
    clc
    adc [BoxFontInfoPointer],y
    ldy #FONT_INFO_DESCENT
    clc
    adc [BoxFontInfoPointer],y
    rts
.endproc

;; Puts the style and the colors back, and the port's font if a change was done while the last line was drawn. A
;; change that goes away with the spaces at a line's start doesn't count.
.proc RestoreText
    ldy #BOX_OLD_STYLE
    lda [BoxState],y
    and #$FF
    pha
    ldx #TOOL_SET_TEXT_FACE
    jsl ToolDispatcher
    lda BoxFontChanged
    beq Colors
    ldy #BOX_OLD_FAMILY
    lda [BoxState],y
    sta BoxValue
    ldy #BOX_OLD_STYLE
    lda [BoxState],y
    jsr InstallBoxFont

    ;; The colors.
    Colors:
    ldy #BOX_OLD_TEXT_COLOR
    lda [BoxState],y
    pha
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    ldy #BOX_OLD_BACKGROUND
    lda [BoxState],y
    pha
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    rts
.endproc

;; Has a font be the port's, with the Font Manager.
;; In: A = the style and size
;; Out: carry = set for an error
.proc InstallBoxFont
    pha
    lda BoxValue
    pha
    pea 0
    ldx #TOOL_INSTALL_FONT
    jsl ToolDispatcher
    bcc Installed
    rts

    ;; The line can be higher now.
    Installed:
    jsr UpdateHeight
    clc
    rts
.endproc

;; Reads a word of the text.
;; In: A = its place
;; Out: A = the word
.proc ReadValue
    tay
    lda [BoxText],y
    rts
.endproc

;; Adds the characters that were read to the line, if they fit.
.proc AddWord
    pea 0
    lda BoxText
    clc
    adc BoxLineLength
    sta BoxValue
    lda BoxText + 2
    adc #0
    pha
    lda BoxValue
    pha
    lda BoxAhead
    pha
    ldx #TOOL_TEXT_WIDTH
    jsl ToolDispatcher
    pla
    clc
    adc BoxTextWidth
    cmp BoxWidth
    beq Fits
    bmi Fits
    stz BoxTextEnded
    inc BoxLineEnded
    rts

    ;; The line is longer.
    Fits:
    sta BoxTextWidth
    jsr CurrentPlace
    sta BoxLineLength
    lda BoxNewSpaces
    clc
    adc BoxSpaces
    sta BoxSpaces
    stz BoxNewSpaces
    stz BoxAhead
    stz BoxFirstWord
    rts
.endproc

;; Finds how much of a word goes in a line that is too narrow for all of it, from its end on.
.proc ShortenWord
    dec BoxAhead
    jsr AddWord
    lda BoxAhead
    bne CheckLength
    lda BoxLineLength
    bne CheckLength
    stz BoxLineEnded
    inc BoxTextEnded

    ;; Goes on until what is left fits, or nothing is left.
    CheckLength:
    lda BoxAhead
    bne ShortenWord
    inc BoxLineEnded
    rts
.endproc
