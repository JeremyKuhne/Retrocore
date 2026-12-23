; retrocore: style=strict
;; LineEdit's table of functions and its calls. A call gets the tool set's direct page in A.

;; The functions of the tool set, for the Tool Locator: the count and the address before each.
LineEditFunctions:
    .dword (LEBootInit - LineEditFunctions) / 4
    .dword FIRMWARE_BANK + LEBootInit - 1
    .dword FIRMWARE_BANK + LEStartUp - 1
    .dword FIRMWARE_BANK + LEShutDown - 1
    .dword FIRMWARE_BANK + LEVersion - 1
    .dword FIRMWARE_BANK + LEReset - 1
    .dword FIRMWARE_BANK + LEStatus - 1
    .dword FIRMWARE_BANK + EndShort - 1
    .dword FIRMWARE_BANK + EndShort - 1
    .dword FIRMWARE_BANK + LENew - 1
    .dword FIRMWARE_BANK + LEDispose - 1
    .dword FIRMWARE_BANK + LESetText - 1
    .dword FIRMWARE_BANK + LEIdle - 1
    .dword FIRMWARE_BANK + LEClick - 1
    .dword FIRMWARE_BANK + LESetSelect - 1
    .dword FIRMWARE_BANK + LEActivate - 1
    .dword FIRMWARE_BANK + LEDeactivate - 1
    .dword FIRMWARE_BANK + LEKey - 1
    .dword FIRMWARE_BANK + LECut - 1
    .dword FIRMWARE_BANK + LECopy - 1
    .dword FIRMWARE_BANK + LEPaste - 1
    .dword FIRMWARE_BANK + LEDelete - 1
    .dword FIRMWARE_BANK + LEInsert - 1
    .dword FIRMWARE_BANK + LEUpdate - 1
    .dword FIRMWARE_BANK + LETextBox - 1
    .dword FIRMWARE_BANK + LEFromScrap - 1
    .dword FIRMWARE_BANK + LEToScrap - 1
    .dword FIRMWARE_BANK + LEScrapHandle - 1
    .dword FIRMWARE_BANK + LEGetScrapLen - 1
    .dword FIRMWARE_BANK + LESetScrapLen - 1
    .dword FIRMWARE_BANK + LESetHilite - 1
    .dword FIRMWARE_BANK + LESetCaret - 1
    .dword FIRMWARE_BANK + LETextBox2 - 1
    .dword FIRMWARE_BANK + LESetJust - 1
    .dword FIRMWARE_BANK + LEGetTextHand - 1
    .dword FIRMWARE_BANK + LEGetTextLen - 1
    .dword FIRMWARE_BANK + GetLEDefProc - 1

;; LEBootInit: does nothing.
.proc LEBootInit
    jmp EndShort
.endproc

;; LEStartUp: clears the direct page, makes the scrap's block, and has the direct page be the tool set's work area.
.proc LEStartUp
    cmp #0
    beq Start
    ldx #ERROR_STARTED
    ldy #4
    jml EndCall

    ;; The tool set hasn't started.
    Start:
    phd
    lda 9,s
    tcd
    ldx #254

    ;; Clears the direct page, from its end.
    ClearWord:
    stz Number,x
    dex
    dex
    bpl ClearWord
    lda 11,s
    sta Owner
    pea 0
    pea 0
    pea 0
    pea LONGEST_TEXT
    pei (Owner)
    pea ATTRIBUTE_PAGE_ALIGNED
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc StoreHandle
    tax
    pla
    pla
    jmp EndLongWithError

    ;; The scrap's handle.
    StoreHandle:
    pla
    sta ScrapHandle
    pla
    sta ScrapHandle + 2
    lda 9,s
    pea 0
    pea LINE_EDIT_TOOL_SET
    pea 0
    pha
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    jmp EndLong
.endproc

;; LEShutDown: frees the scrap, and has the tool set have no work area.
.proc LEShutDown
    phd
    tcd
    bne FreeScrap
    ldx #ERROR_NOT_STARTED
    jmp EndNoParametersWithError

    ;; The tool set is active.
    FreeScrap:
    pei (ScrapHandle + 2)
    pei (ScrapHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcc ClearArea
    tax
    jmp EndNoParametersWithError

    ;; It has no work area any more.
    ClearArea:
    pea 0
    pea LINE_EDIT_TOOL_SET
    pea 0
    pea 0
    ldx #TOOL_SET_WAP
    jsl ToolDispatcher
    jmp EndNoParameters
.endproc

;; LEVersion: puts the version in the caller's result: 3.0.
.proc LEVersion
    lda #$0300
    sta 7,s
    jmp EndShort
.endproc

;; LEReset: does nothing, but gives an error if the tool set is active.
.proc LEReset
    cmp #0
    beq Exit
    ldx #ERROR_RESET
    ldy #0
    jml EndCall

    ;; Ends without an error.
    Exit:
    jmp EndShort
.endproc

;; LEStatus: puts the direct page, which isn't 0 for an active tool set, in the caller's result.
.proc LEStatus
    sta 7,s
    jmp EndShort
.endproc

;; LENew: makes an edit record for the port, with a rectangle for the text and one for the view, and puts its handle
;; in the caller's result.
.proc LENew
    ;; The pointer to a rectangle.
    Pointer = $04

    ;; What <Apple2gsToolbox:GetFontInfo> stores: the lines above and below the base line, the width and the leading.
    FontLines = $04

    phd
    tcd
    pea 0
    pea 0
    pea 0
    pea EDIT_SIZE
    pei (Owner)
    pea 0
    pea 0
    pea 0
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc ClearNow
    tax
    bra Failed

    ;; Clears the record.
    ClearNow:
    pla
    sta RecordHandle
    sta 21,s
    pla
    sta RecordHandle + 2
    sta 21,s
    jsr LockRecord
    lda #0
    ldy #EDIT_SIZE
    dey
    dey

    ;; The next two bytes, from the end.
    ClearWord:
    sta [Record],y
    dey
    dey
    bpl ClearWord
    ldy #EDIT_LIMIT
    lda 9,s
    and #$FFFF - PASSWORD_LIMIT
    cmp #LONGEST_TEXT
    bcc StoreLimit
    lda #LONGEST_TEXT

    ;; At most <LONGEST_TEXT> characters. Bit 15 of the limit is for a password.
    StoreLimit:
    sta [Record],y
    txa
    lda 9,s
    and #PASSWORD_LIMIT
    beq MakeText
    lda #PASSWORD_CHARACTER
    ldy #EDIT_PASSWORD
    sta [Record],y

    ;; Makes the block for the text. X should have the limit as its size, but has what the first NewHandle left there,
    ;; a bug of Apple's.
    MakeText:
    pha
    pha
    pea 0
    phx
    pei (Owner)
    pea 0
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcc StoreText
    tax
    jsr UnlockRecord

    ;; Ends with the error.
    Failed:
    pla
    pla
    ldy #10
    jml EndCallWithPage

    ;; Stores its handle, the two rectangles, the port, and what the font needs.
    StoreText:
    pla
    sta [Record]
    ldy #EDIT_TEXT + 2
    pla
    sta [Record],y
    lda 15,s
    sta Pointer
    lda 17,s
    sta Pointer + 2
    lda #EDIT_RECTANGLE
    jsr CopyRectangle
    lda 11,s
    sta Pointer
    lda 13,s
    sta Pointer + 2
    lda #EDIT_VIEW
    jsr CopyRectangle
    pea 0
    pea 0
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    ldy #EDIT_PORT
    pla
    sta [Record],y
    iny
    iny
    pla
    sta [Record],y
    pea 0
    tdc
    clc
    adc #FontLines
    pha
    ldx #TOOL_GET_FONT_INFO
    jsl ToolDispatcher

    ; The base line is below the leading, and the line's height has the lines below the base line too.
    clc
    lda FontLines
    adc FontLines + 6
    ldy #EDIT_BASE_LINE
    sta [Record],y
    adc FontLines + 2
    ldy #EDIT_LINE_HEIGHT
    sta [Record],y
    jsr UnlockRecord
    ldy #10
    jml EndCallWithoutError
.endproc

;; Copies a rectangle of 8 bytes into the edit record.
;; In: A = the place in the record
.proc CopyRectangle
    clc
    adc Record
    sta OtherPointer
    lda Record + 2
    adc #0
    sta OtherPointer + 2
    ldy #6

    ;; The next word, from the end.
    CopyWord:
    lda [Pointer],y
    sta [OtherPointer],y
    dey
    dey
    bpl CopyWord
    rts
.endproc

;; LEDispose: frees an edit record and its text.
.proc LEDispose
    phd
    tcd
    lda 9,s
    sta RecordHandle
    lda 11,s
    sta RecordHandle + 2
    jsr LockRecord
    ldy #EDIT_TEXT + 2
    lda [Record],y
    pha
    lda [Record]
    pha
    jsr UnlockRecord
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcc FreeRecord
    tax
    jmp EndLongWithError

    ;; Frees the record.
    FreeRecord:
    lda 11,s
    pha
    lda 11,s
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    bcc Exit
    tax
    jmp EndLongWithError

    ;; Ends without an error.
    Exit:
    jmp EndLong
.endproc

;; LESetText: copies characters into an edit record, at most as many as it has room for, and puts the caret after
;; them.
.proc LESetText
    phd
    tcd
    ldx #10
    jsr BeginEdit
    lda 13,s
    ldy #EDIT_LIMIT
    cmp [Record],y
    bcc StoreLength
    lda [Record],y

    ;; The number of characters.
    StoreLength:
    ldy #EDIT_LENGTH
    sta [Record],y
    ldy #EDIT_START
    sta [Record],y
    ldy #EDIT_END
    sta [Record],y
    tay
    beq Finish
    dey
    lda 15,s
    sta Source
    lda 17,s
    sta Source + 2
    sep #%00100000

    ;; Copies them, from the last one on.
    CopyCharacter:
    .a8
    lda [Source],y
    sta [TextPointer],y
    dey
    bpl CopyCharacter
    rep #%00100000

    ;; Ends the call.
    Finish:
    .a16
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEIdle: changes the caret when it is time for that.
.proc LEIdle
    phd
    tcd
    ldx #4
    jsr BeginEdit
    ldy #EDIT_CARET_BLINKS
    lda [Record],y
    beq Finish
    lda TickCounter + 2
    ldy #EDIT_CARET_TIME + 2
    cmp [Record],y
    bcc Finish
    bne Change
    lda TickCounter
    ldy #EDIT_CARET_TIME
    cmp [Record],y
    bcc Finish

    ;; It is time. How long until the next change?
    Change:
    pea 0
    pea 0
    ldx #TOOL_GET_CARET_TIME
    jsl ToolDispatcher
    ldx #0
    pla
    bne StoreTime
    lda #CARET_BLINK_TICKS
    inx

    ;; Stores the ticks for the next change. Where the low word of the caret's time is 0, the caret doesn't change
    ;; now.
    StoreTime:
    ldy #EDIT_CARET_TIME
    clc
    adc TickCounter
    sta [Record],y
    iny
    iny
    pla
    adc TickCounter + 2
    sta [Record],y
    cpx #0
    bne Finish
    jsr ToggleCaret
    ldy #EDIT_CARET_SHOWS
    lda #1
    eor [Record],y
    sta [Record],y

    ;; Ends the call.
    Finish:
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEClick: selects text while the mouse's button is down. A click with Shift has the selection end there, a double
;; click selects words, and a third click selects all the text.
.proc LEClick
    ;; The pointer to the event's record.
    EventRecord = $04

    ;; The start of the word that was double-clicked.
    FirstWordStart = $08

    ;; Its end.
    FirstWordEnd = $0A

    phd
    tcd
    ldx #8
    jsr BeginEdit
    stz BeforeAnchor
    lda 13,s
    sta EventRecord
    lda 15,s
    sta EventRecord + 2
    ldy #EVENT_MESSAGE
    lda [EventRecord],y
    sta Button
    ldy #EVENT_PLACE
    lda [EventRecord],y
    sta MouseLine
    iny
    iny
    lda [EventRecord],y
    sta MouseColumn
    pea 0
    tdc
    clc
    adc #MouseLine
    pha
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    jsr FindCharacter
    bcc InView
    jmp Finish

    ;; The mouse is in the view, at the character <MouseLine>. Is this a double click?
    InView:
    jsr HideCaret
    jsr ToggleSelection
    lda MouseLine
    cmp LastClickPlace
    bne SingleClick
    pea 0
    pea 0
    ldx #TOOL_GET_DBL_TIME
    jsl ToolDispatcher
    pla
    asl a
    sta DoubleClickTicks
    pla
    sec
    ldy #EVENT_TIME
    lda [EventRecord],y
    sbc LastClickTime
    tax
    iny
    iny
    lda [EventRecord],y
    sbc LastClickTime + 2
    bne SingleClick
    cpx DoubleClickTicks
    bcs SingleClick
    lda WordsSelected
    bne SelectAll
    inc WordsSelected
    lda MouseLine
    jsr FindWord
    lda WordStart
    sta FirstWordStart
    ldy #EDIT_START
    sta [Record],y
    lda WordEnd
    sta FirstWordEnd
    bra StoreEnd

    ;; The third click.
    SelectAll:
    lda #0
    ldy #EDIT_START
    sta [Record],y
    ldy #EDIT_LENGTH
    lda [Record],y
    ldy #EDIT_END
    sta [Record],y
    jsr ShowCaret
    jsr ToggleSelection

    ;; Waits until the button is up.
    WaitRelease:
    pea 0
    pei (Button)
    ldx #TOOL_WAIT_MOUSE_UP
    jsl ToolDispatcher
    pla
    bne WaitRelease
    jmp Finish

    ;; One click: without Shift the selection starts here.
    SingleClick:
    stz WordsSelected
    ldy #EVENT_MODIFIERS
    lda [EventRecord],y
    and #MODIFIER_SHIFT
    bne SelectTo
    lda MouseLine
    ldy #EDIT_START
    sta [Record],y
    bra StoreEnd

    ;; With Shift it ends here.
    SelectTo:
    lda MouseLine

    ;; Stores the end, and what the next click needs.
    StoreEnd:
    ldy #EDIT_END
    sta [Record],y
    lda MouseLine
    sta LastClickPlace
    ldy #EVENT_TIME
    lda [EventRecord],y
    sta LastClickTime
    iny
    iny
    lda [EventRecord],y
    sta LastClickTime + 2
    jsr ShowCaret
    jsr ToggleSelection

    ;; Follows the mouse until the button is up.
    Track:
    pea 0
    pei (Button)
    ldx #TOOL_WAIT_MOUSE_UP
    jsl ToolDispatcher
    pla
    bne MoveEnd
    jsr ShowCaret

    ;; Ends the call.
    Finish:
    jsr FinishEdit
    jmp EndEdit

    ;; Has the mouse moved to another character? Words are selected as a whole.
    MoveEnd:
    pea 0
    tdc
    clc
    adc #MouseLine
    pha
    ldx #TOOL_GET_MOUSE
    jsl ToolDispatcher
    jsr FindCharacter
    bcs Track
    lda MouseLine
    ldy #EDIT_END
    cmp [Record],y
    beq Track
    lda WordsSelected
    beq ChangeEnd
    lda MouseLine
    jsr FindWord
    lda MouseLine
    cmp FirstWordStart
    bcc WordBack
    lda BeforeAnchor
    beq WordForward
    lda FirstWordStart
    jsr SetAnchor
    stz BeforeAnchor

    ;; After the first word: the end is the end of the word under the mouse.
    WordForward:
    lda WordEnd
    bra StoreMouse

    ;; Before the first word: the selection starts at the end of the first word, and ends at the start of the one
    ;; under the mouse.
    WordBack:
    lda BeforeAnchor
    bne StartOfWord
    lda FirstWordEnd
    jsr SetAnchor
    inc BeforeAnchor

    ;; The start of the word under the mouse.
    StartOfWord:
    lda WordStart

    ;; The end of the selection to be.
    StoreMouse:
    sta MouseLine

    ;; Draws what changes between the old end and the new one.
    ChangeEnd:
    jsr HideCaret
    ldy #EDIT_END
    lda [Record],y
    sta From
    lda MouseLine
    sta To
    sta [Record],y
    jsr ToggleSelection::ToggleRange
    jmp Track
.endproc

;; Has the selection start at the other end of the word that was double-clicked, and draws the word again.
;; In: A = the new start
.proc SetAnchor
    ;; The start of the word that was double-clicked.
    FirstWordStart = $08

    ;; Its end.
    FirstWordEnd = $0A

    ldy #EDIT_START
    sta [Record],y
    lda FirstWordStart
    sta From
    lda FirstWordEnd
    sta To
    jsr ToggleSelection::ToggleRange
    rts
.endproc

;; LESetSelect: selects the characters between two places.
.proc LESetSelect
    phd
    tcd
    ldx #8
    jsr BeginEdit
    jsr HideCaret
    jsr ToggleSelection
    lda 15,s
    ldy #EDIT_START
    sta [Record],y
    lda 13,s
    ldy #EDIT_END
    sta [Record],y
    jsr LimitSelection
    jsr ShowCaret
    jsr ToggleSelection
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEActivate: shows the selection or the caret.
.proc LEActivate
    phd
    tcd
    ldx #4
    jsr BeginEdit
    ldy #EDIT_ACTIVE
    lda [Record],y
    bne Finish
    lda #1
    sta [Record],y
    jsr ShowCaret
    jsr ToggleSelection

    ;; Ends the call.
    Finish:
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEDeactivate: hides the selection or the caret.
.proc LEDeactivate
    phd
    tcd
    ldx #4
    jsr BeginEdit
    ldy #EDIT_ACTIVE
    lda [Record],y
    beq Finish
    jsr HideCaret
    jsr ToggleSelection
    ldy #EDIT_ACTIVE
    lda #0
    sta [Record],y

    ;; Ends the call.
    Finish:
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEKey: does what a key does: the arrows move the caret or the end of the selection, some keys delete, and any other
;; character goes in place of the selection.
;;
;; Control-F, Control-X and Control-Y also delete the selection alone when there is one.
.proc LEKey
    phd
    tcd
    ldx #8
    jsr BeginEdit
    ldx #TOOL_OBSCURE_CURSOR
    jsl ToolDispatcher
    jsr HideCaret
    lda 13,s
    sta Modifiers
    lda 15,s
    sta Key
    cmp #KEY_DELETE_NEXT
    beq DeleteNext
    cmp #KEY_DELETE_ALL
    beq DeleteAll
    cmp #KEY_DELETE_TO_END
    beq DeleteToEnd
    cmp #KEY_DELETE
    beq DeleteBefore
    cmp #KEY_LEFT
    beq Left
    cmp #KEY_RIGHT
    beq ToRight
    jmp TypeCharacter

    ;; The right arrow.
    ToRight:
    jmp Right

    ;; Deletes the character after the caret: selects it first.
    DeleteNext:
    jsr CompareSelection
    bne Delete
    ldy #EDIT_END
    lda [Record],y
    ldy #EDIT_LENGTH
    cmp [Record],y
    beq Finish
    inc a
    ldy #EDIT_END
    sta [Record],y
    bra Delete

    ;; Deletes all the text: the selection starts at 0.
    DeleteAll:
    jsr CompareSelection
    bne Delete
    lda #0
    sta [Record],y
    bra SelectToEnd

    ;; Deletes from the caret on.
    DeleteToEnd:
    jsr CompareSelection
    bne Delete

    ;; The selection ends after the last character.
    SelectToEnd:
    ldy #EDIT_LENGTH
    lda [Record],y
    ldy #EDIT_END
    sta [Record],y
    bra Delete

    ;; Deletes the character before the caret.
    DeleteBefore:
    jsr CompareSelection
    bne Delete
    lda [Record],y
    beq Finish
    lda [Record],y
    dec a
    sta [Record],y

    ;; Deletes the selection, and draws the text from there on.
    Delete:
    jsr OrderSelection
    jsr RangeFromStart
    jsr DeleteSelection
    jsr DrawEditText

    ;; Ends the call.
    Finish:
    jmp TypeCharacter::Finish

    ;; The left arrow. With Option it goes to the start of the word.
    Left:
    jsr KeepSelection
    lda Modifiers
    and #MODIFIER_OPTION
    beq LeftApple

    ;; Finds the word before the place.
    LeftWord:
    ldy #EDIT_END
    lda [Record],y
    beq Finish
    dec a
    jsr FindWord
    jsr CompareSelection
    bne LeftToWord
    lda WordEnd
    sta [Record],y
    tax
    lda Modifiers
    and #MODIFIER_SHIFT
    beq LeftToWord
    stx From

    ;; The selection ends at the word's start.
    LeftToWord:
    ldy #EDIT_END
    lda WordStart
    sta [Record],y
    lda Modifiers
    and #MODIFIER_SHIFT
    beq LeftCaret
    ldy #EDIT_START
    lda [Record],y
    cmp WordStart
    bne DrawChange
    lda From
    sta [Record],y
    jsr KeepSelection
    bra LeftWord

    ;; With Apple it goes to the start of the text.
    LeftApple:
    lda Modifiers
    and #MODIFIER_APPLE
    beq LeftOne
    lda #0
    ldy #EDIT_END
    sta [Record],y

    ;; With Shift the selection's end moves by one character.
    LeftOne:
    lda Modifiers
    and #MODIFIER_SHIFT
    beq LeftCaret
    ldy #EDIT_END
    lda [Record],y
    beq DrawChange
    dec a
    sta [Record],y
    bra DrawChange

    ;; Without Shift the caret goes to the selection's start, or back by one where there is only the caret.
    LeftCaret:
    jsr OrderSelection
    ldy #EDIT_START
    lda [Record],y
    beq StoreCaret
    ldy #EDIT_END
    cmp [Record],y
    bne StoreCaret
    dec a

    ;; Has the caret be at A.
    StoreCaret:
    ldy #EDIT_START
    sta [Record],y

    ;; Has the selection end at A.
    StoreEnd:
    ldy #EDIT_END
    sta [Record],y

    ;; Draws the characters that are selected now and weren't before, or the other way around.
    DrawChange:
    lda Modifiers
    and #MODIFIER_SHIFT
    beq Draw
    ldy #EDIT_END
    lda [Record],y
    sta To

    ;; The range is ready.
    Draw:
    jsr ToggleSelection::ToggleRange

    ;; Ends the call.
    Finished:
    jmp TypeCharacter::Finish

    ;; The right arrow. With Option it goes to the end of the word.
    Right:
    jsr KeepSelection
    lda Modifiers
    and #MODIFIER_OPTION
    beq RightApple

    ;; Finds the word after the place.
    RightWord:
    ldy #EDIT_END
    lda [Record],y
    ldy #EDIT_LENGTH
    cmp [Record],y
    beq Finished
    jsr FindWord
    jsr CompareSelection
    bne RightToWord
    lda WordStart
    sta [Record],y
    tax
    lda Modifiers
    and #MODIFIER_SHIFT
    beq RightToWord
    stx From

    ;; The selection ends at the word's end.
    RightToWord:
    ldy #EDIT_END
    lda WordEnd
    sta [Record],y
    lda Modifiers
    and #MODIFIER_SHIFT
    beq RightCaret
    ldy #EDIT_START
    lda [Record],y
    cmp WordEnd
    bne ToDraw
    lda From
    sta [Record],y
    jsr KeepSelection
    bra RightWord

    ;; With Apple it goes to the end of the text.
    RightApple:
    lda Modifiers
    and #MODIFIER_APPLE
    beq RightOne
    ldy #EDIT_LENGTH
    lda [Record],y
    ldy #EDIT_END
    sta [Record],y

    ;; With Shift the selection's end moves by one character.
    RightOne:
    lda Modifiers
    and #MODIFIER_SHIFT
    beq RightCaret
    ldy #EDIT_END
    lda [Record],y
    ldy #EDIT_LENGTH
    cmp [Record],y
    beq ToDraw
    inc a
    jmp StoreEnd

    ;; Without Shift the caret goes to the selection's end, or on by one where there is only the caret.
    RightCaret:
    jsr OrderSelection
    ldy #EDIT_END
    lda [Record],y
    ldy #EDIT_LENGTH
    cmp [Record],y
    beq ToCaret
    ldy #EDIT_START
    cmp [Record],y
    bne ToCaret
    inc a

    ;; Goes to <StoreCaret>.
    ToCaret:
    jmp StoreCaret

    ;; Goes to <DrawChange>.
    ToDraw:
    jmp DrawChange
.endproc

;; Has the range be from the selection's end to its start, to draw what changes.
.proc KeepSelection
    ldy #EDIT_END
    lda [Record],y
    sta From
    ldy #EDIT_START
    lda [Record],y
    sta To
    rts
.endproc

;; Puts the key's character in place of the selection, for <LEKey>.
.proc TypeCharacter
    lda #1
    sta SourceLength
    stz Source + 2
    clc
    tdc
    adc #Key
    sta Source
    jsr OrderSelection
    jsr ToggleSelection
    jsr RangeFromStart
    jsr ReplaceSelection
    jsr DrawEditText

    ;; Shows the caret, and ends the call.
    Finish:
    jsr ShowCaret
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LECut: copies the selection to LineEdit's scrap, and deletes it.
.proc LECut
    phd
    tcd
    lda 11,s
    pha
    lda 11,s
    pha
    jsl FIRMWARE_BANK + CallCopy
    bcs Failed
    lda 11,s
    pha
    lda 11,s
    pha
    jsl FIRMWARE_BANK + CallDelete
    bcs Failed
    jmp EndLong

    ;; Ends with the error.
    Failed:
    tax
    jmp EndLongWithError
.endproc

;; Calls <LECopy> with the direct page in A.
.proc CallCopy
    tdc
    jsl FIRMWARE_BANK + LECopy
    rtl
.endproc

;; Calls <LEDelete> with the direct page in A.
.proc CallDelete
    tdc
    jsl FIRMWARE_BANK + LEDelete
    rtl
.endproc

;; LECopy: copies the selection to LineEdit's scrap. With only a caret the scrap's length is 0 after the call, and its
;; old text stays in the block.
.proc LECopy
    phd
    tcd
    ldx #4
    jsr BeginEdit
    jsr OrderSelection
    jsr CountSelected
    sta ScrapLength
    cmp #0
    beq Finish
    jsr PointToSelection
    jsr LockScrap
    ldy ScrapLength
    tya
    ror a
    bcs FirstWord
    dey

    ;; The place of the last word, or of the last byte's word.
    FirstWord:
    dey

    ;; Copies the text, two bytes at a time from the end.
    CopyWord:
    lda [Selected],y
    sta [Source],y
    dey
    dey
    bpl CopyWord
    jsr UnlockScrap

    ;; Ends the call.
    Finish:
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEPaste: puts LineEdit's scrap in place of the selection.
.proc LEPaste
    phd
    tcd
    ldx #4
    jsr BeginEdit
    jsr OrderSelection
    jsr HideCaret
    jsr ToggleSelection
    jsr RangeFromStart
    jsr LockScrap
    lda ScrapLength
    sta SourceLength
    jsr ReplaceSelection
    jsr UnlockScrap
    jsr DrawEditText
    jsr ShowCaret
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEDelete: deletes the selection.
.proc LEDelete
    phd
    tcd
    ldx #4
    jsr BeginEdit
    jsr OrderSelection
    jsr HideCaret
    jsr RangeFromStart
    jsr DeleteSelection
    jsr DrawEditText
    jsr ShowCaret
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEInsert: inserts text before the selection, which stays selected.
.proc LEInsert
    phd
    tcd
    ldx #10
    jsr BeginEdit
    jsr OrderSelection
    jsr HideCaret
    jsr ToggleSelection
    lda 13,s
    ldy #EDIT_LIMIT
    cmp [Record],y
    bcc Insert
    lda [Record],y

    ;; At most as many characters as the record can have.
    Insert:
    sta SourceLength
    lda 15,s
    sta Source
    lda 17,s
    sta Source + 2
    jsr RangeFromStart
    jsr InsertText
    jsr DrawEditText
    jsr ShowCaret
    jsr ToggleSelection
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LEUpdate: draws an edit record's text and its selection.
.proc LEUpdate
    phd
    tcd
    ldx #4
    jsr BeginEdit
    jsr HideCaret
    stz From
    jsr DrawEditText
    jsr ShowCaret
    jsr ToggleSelection
    jsr FinishEdit
    jmp EndEdit
.endproc

;; LETextBox: draws text in a rectangle, which it erases first. Each Return starts another line. The call makes an
;; edit record for it, and frees it at the end.
;;
;; Without characters it does nothing, a bug of Apple's, and takes as many bytes of parameters away as the last call
;; that used <LockEdit> had.
.proc LETextBox
    ;; The left side of the rectangle.
    TextLeft = $00

    ;; The base line.
    BaseLine = $02

    ;; The rectangle's width.
    BoxWidth = $08

    ;; The number of characters in the line.
    LineLength = $0A

    ;; The pointer to the text.
    Characters = $14

    ;; The number of characters.
    Length = $18

    ;; The pointer to the rectangle, then to the line's text.
    Line = $30

    ;; The place of the next character.
    Next = $34

    phd
    tcd
    lda 15,s
    bne Start
    jmp Finish

    ;; There is text.
    Start:
    sta Length
    lda 11,s
    sta Line
    lda 13,s
    sta Line + 2
    lda 17,s
    sta Characters
    lda 19,s
    sta Characters + 2
    stz Next
    pea 0
    pea 0
    pei (Line + 2)
    pei (Line)
    pei (Line + 2)
    pei (Line)
    pea 1
    jsl FIRMWARE_BANK + CallNew
    bcc Prepare
    tax
    pla
    pla
    ldy #12
    jml EndCallWithPage

    ;; Has the record's port be the port, and finds the first line.
    Prepare:
    pla
    sta RecordHandle
    pla
    sta RecordHandle + 2
    ldx #12
    jsr LockEdit
    pei (Line + 2)
    pei (Line)
    ldx #TOOL_ERASE_RECT
    jsl ToolDispatcher
    ldy #EDIT_RECTANGLE + 6
    lda [Record],y
    sec
    ldy #EDIT_RECTANGLE + 2
    sbc [Record],y
    sta BoxWidth
    lda [Record],y
    sta TextLeft
    ldy #EDIT_RECTANGLE
    lda [Record],y
    clc
    ldy #EDIT_BASE_LINE
    adc [Record],y
    sta BaseLine

    ;; The pointer to the line.
    NextLine:
    clc
    lda Characters
    adc Next
    sta Line
    lda Characters + 2
    adc #0
    sta Line + 2
    stz LineLength
    ldy Next

    ;; Counts the characters up to a Return.
    FindReturn:
    lda [Characters],y
    iny
    and #$00FF
    cmp #KEY_RETURN
    beq DrawLine
    inc LineLength
    cpy Length
    bcc FindReturn

    ;; The end of the line. Has it characters, and how is it justified?
    DrawLine:
    sty Next
    lda LineLength
    beq Down
    lda 9,s
    bne Justify
    pei (TextLeft)
    bra Draw

    ;; How many pixels are left?
    Justify:
    pea 0
    pei (Line + 2)
    pei (Line)
    pei (LineLength)
    ldx #TOOL_TEXT_WIDTH
    jsl ToolDispatcher
    sec
    lda BoxWidth
    sbc 1,s
    bcs StoreSpace
    lda #0

    ;; None, for a line that is too wide.
    StoreSpace:
    sta 1,s
    lda 11,s
    bmi AddLeft
    lda 1,s
    lsr a
    sta 1,s

    ;; All of them go before the text, or half of them for a text in the middle.
    AddLeft:
    pla
    clc
    adc TextLeft
    pha

    ;; Draws the line.
    Draw:
    pei (BaseLine)
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    pei (Line + 2)
    pei (Line)
    pei (LineLength)
    ldx #TOOL_DRAW_TEXT
    jsl ToolDispatcher

    ;; The next line, if there is one.
    Down:
    lda Next
    cmp Length
    bcs Dispose
    clc
    lda BaseLine
    ldy #EDIT_LINE_HEIGHT
    adc [Record],y
    sta BaseLine
    jmp NextLine

    ;; Frees the edit record.
    Dispose:
    jsr FinishEdit
    pei (RecordHandle + 2)
    pei (RecordHandle)
    jsl FIRMWARE_BANK + CallDispose
    bcc Finish
    tax
    jmp EndEditWithError

    ;; Ends the call. Only <LockEdit> stores the bytes of the parameters, which <EndEdit> takes away.
    Finish:
    jmp EndEdit
.endproc

;; Calls <LENew> with the direct page in A.
.proc CallNew
    tdc
    jsl FIRMWARE_BANK + LENew
    rtl
.endproc

;; Calls <LEDispose> with the direct page in A.
.proc CallDispose
    tdc
    jsl FIRMWARE_BANK + LEDispose
    rtl
.endproc

;; LEFromScrap: copies the text of the Scrap Manager's scrap to LineEdit's.
.proc LEFromScrap
    phd
    tcd
    pea 0
    pea 0
    pea 0
    ldx #TOOL_GET_SCRAP_SIZE
    jsl ToolDispatcher
    bcs Failed
    plx
    pla
    bne TooLarge
    cpx #LONGEST_TEXT + 1
    bcc TakeHandle

    ;; The scrap has too many characters.
    TooLarge:
    ldx #ERROR_SCRAP_TOO_LARGE
    jmp EndNoParametersWithError

    ;; The scrap's text.
    TakeHandle:
    stx ScrapLength
    pea 0
    pea 0
    pea 0
    ldx #TOOL_GET_SCRAP_HANDLE
    jsl ToolDispatcher
    bcc Copy

    ;; Ends with the error.
    Failed:
    tax
    pla
    pla
    jmp EndNoParametersWithError

    ;; Copies it.
    Copy:
    pla
    sta TextHandle
    pla
    sta TextHandle + 2
    jsr LockText
    jsr LockScrap
    ldy ScrapLength
    tya
    ror a
    bcs FirstWord
    dey

    ;; The place of the last word, or of the last byte's word.
    FirstWord:
    dey

    ;; The next two bytes, from the end.
    CopyWord:
    lda [TextPointer],y
    sta [Source],y
    dey
    dey
    bpl CopyWord
    jsr UnlockText
    jsr UnlockScrap
    jmp EndNoParameters
.endproc

;; LEToScrap: has LineEdit's scrap be the Scrap Manager's, as text.
.proc LEToScrap
    phd
    tcd
    ldx #TOOL_ZERO_SCRAP
    jsl ToolDispatcher
    jsr LockScrap
    pea 0
    pei (ScrapLength)
    pea 0
    pei (Source + 2)
    pei (Source)
    ldx #TOOL_PUT_SCRAP
    jsl ToolDispatcher
    bcc Finish
    tax
    jsr UnlockScrap
    jmp EndNoParametersWithError

    ;; Ends the call.
    Finish:
    jsr UnlockScrap
    jmp EndNoParameters
.endproc

;; LEScrapHandle: puts the handle of LineEdit's scrap in the caller's result.
.proc LEScrapHandle
    phd
    tcd
    lda ScrapHandle + 2
    sta 11,s
    lda ScrapHandle
    sta 9,s
    jmp EndNoParameters
.endproc

;; LEGetScrapLen: puts the number of characters in LineEdit's scrap in the caller's result.
.proc LEGetScrapLen
    phd
    tcd
    lda ScrapLength
    sta 9,s
    jmp EndNoParameters
.endproc

;; LESetScrapLen: sets the number of characters in LineEdit's scrap.
.proc LESetScrapLen
    phd
    tcd
    lda 9,s
    cmp #LONGEST_TEXT
    bcc Store
    lda #LONGEST_TEXT

    ;; At most <LONGEST_TEXT>.
    Store:
    sta ScrapLength
    ldy #2
    jml EndCallWithoutError
.endproc

;; LESetHilite: sets the program's routine for a selection.
.proc LESetHilite
    phd
    tcd
    pea EDIT_HIGHLIGHT_HOOK
    jmp LESetCaret::StoreHook
.endproc

;; LESetCaret: sets the program's routine for the caret.
.proc LESetCaret
    phd
    tcd
    pea EDIT_CARET_HOOK

    ;; Stores the pointer at the place on the stack.
    StoreHook:
    lda 11,s
    sta RecordHandle
    lda 13,s
    sta RecordHandle + 2
    jsr LockRecord
    ply
    lda 13,s
    sta [Record],y
    iny
    iny
    lda 15,s
    sta [Record],y
    jsr UnlockRecord
    ldy #8
    jml EndCallWithoutError
.endproc

;; LESetJust: sets the justification of an edit record.
.proc LESetJust
    phd
    tcd
    lda 9,s
    sta RecordHandle
    lda 11,s
    sta RecordHandle + 2
    jsr LockRecord
    lda 13,s
    ldy #EDIT_JUSTIFICATION
    sta [Record],y
    jsr UnlockRecord
    ldy #6
    jml EndCallWithoutError
.endproc

;; LEGetTextHand: puts the handle of an edit record's text in the caller's result.
.proc LEGetTextHand
    phd
    tcd
    lda 9,s
    sta RecordHandle
    lda 11,s
    sta RecordHandle + 2
    jsr LockRecord
    lda [Record]
    sta 13,s
    ldy #EDIT_TEXT + 2
    lda [Record],y
    sta 15,s
    jsr UnlockRecord
    ldy #4
    jml EndCallWithoutError
.endproc

;; LEGetTextLen: puts the number of an edit record's characters in the caller's result.
.proc LEGetTextLen
    phd
    tcd
    lda 9,s
    sta RecordHandle
    lda 11,s
    sta RecordHandle + 2
    jsr LockRecord
    ldy #EDIT_LENGTH
    lda [Record],y
    sta 13,s
    jsr UnlockRecord
    ldy #4
    jml EndCallWithoutError
.endproc
