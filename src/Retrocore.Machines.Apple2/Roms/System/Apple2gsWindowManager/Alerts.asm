; retrocore: style=strict
;; The calls that show an alert, a small window with a text, an icon and up to three buttons.

;; AlertWindow: shows an alert and waits for one of its buttons. The caller's result is the button's number, from 0
;; on.
;;
;; The alert's string starts with a digit for the size, or 0 and the rectangle, and one for the icon. The character
;; after that is between the text and the titles of the buttons, and between these.
;; Out: A = 0, or an error, carry = set for an error
.proc AlertWindow
    ;; The reference to the alert's string, as the caller has it: its low word.
    ReferenceLow = $01

    ;; Its high word.
    ReferenceHigh = $03

    ;; The rectangle of the alert, and later that of a button: its top.
    AlertTop = $09

    ;; Its left side.
    AlertLeft = $0B

    ;; Its bottom.
    AlertBottom = $0D

    ;; Its right side.
    AlertRight = $0F

    ;; The scan-line control byte of the screen. A record for the icon's pixels starts here.
    ScreenBits = $11

    ;; The handles of the titles of up to three buttons.
    ButtonTitles = $25

    ;; A handle.
    AlertBlock = $31

    ;; The pointer to its block.
    AlertPointer = $35

    ;; The pointer to the window: its low word.
    PortLow = $73

    ;; Its high word.
    PortHigh = $75

    ;; The return addresses, which move over the parameters.
    ReturnLow = $7A

    ;; The next word of them.
    ReturnMiddle = $7C

    ;; Their last word.
    ReturnHigh = $7E

    ;; The reference to the alert's string, and then the pointer to its next character.
    AlertString = $80

    ;; The pointer to the pointers to the substitution strings.
    Substitutions = $84

    ;; The flags.
    AlertFlags = $88

    ;; The caller's result.
    AlertResult = $8A

    jsl IncrementBusyVector
    phb
    phd
    tsc
    sec
    sbc #$76
    tcs
    tcd
    phk
    plb
    stz ReferenceLow
    stz ReferenceHigh
    lda AlertFlags
    and #ALERT_REFERENCE_KIND
    beq MakeWindow
    pha
    ldy AlertString
    ldx AlertString + 2
    sty ReferenceLow
    stx ReferenceHigh
    pla
    cmp #ALERT_REFERENCE_HANDLE
    beq LockString
    pha
    pha
    pea RESOURCE_ALERT
    phx
    phy
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    plx
    stx AlertString
    plx
    stx AlertString + 2
    bcc LockString
    tay
    brl End

    ;; The string has a handle: locks it, and has the pointer to it.
    LockString:
    ldy #HANDLE_ATTRIBUTES
    lda [AlertString],y
    ora #ATTRIBUTE_LOCKED
    sta [AlertString],y
    dey
    dey
    lda [AlertString],y
    tay
    lda [AlertString]
    sta AlertString
    sty AlertString + 2

    ;; Makes the parameters for the window.
    MakeWindow:
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    pha
    ldx #TOOL_GET_MASTER_SCB
    jsl ToolDispatcher
    pla
    sta ScreenBits
    lda #WINDOW_FLAG_KEEP_HIGHLIGHT
    jsr CallWindowGlobal
    pha
    pha
    pea 0
    pea PARAMETERS_BYTES
    pea SYSTEM_USER
    pea BLOCK_LOCKED_FIXED
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    sta AlertBlock
    pla
    sta AlertBlock + 2
    jsr LoadAlertPointer
    ldy #(PARAMETERS_BYTES - 2)
    lda #0

    ;; The next word, from the end.
    ClearWord:
    sta [AlertPointer],y
    dey
    dey
    bpl ClearWord
    lda #PARAMETERS_BYTES
    sta [AlertPointer]
    ldy #PARAMETERS_FRAME
    lda #FRAME_ALERT | FRAME_VISIBLE | FRAME_CONTROLS_INDEPENDENT | FRAME_HIGHLIGHTED
    sta [AlertPointer],y
    ldy #PARAMETERS_CONTENT_DRAW
    lda #DrawNothing & $FFFF
    sta [AlertPointer],y
    iny
    iny
    lda #FIRMWARE_BANK >> 16
    sta [AlertPointer],y
    ldy #PARAMETERS_BEHIND
    lda #NO_WINDOW
    sta [AlertPointer],y
    iny
    iny
    sta [AlertPointer],y
    jsr NextDigit
    dec a
    bpl FromTable
    ldx #0

    ;; With the digit 0 the string has the rectangle.
    CopyBoxWord:
    lda [AlertString]
    sta AlertTop,x
    jsr NextCharacter::SkipCharacter
    jsr NextCharacter::SkipCharacter
    inx
    inx
    cpx #8
    bne CopyBoxWord
    bra HasBox

    ;; The digits from 1 on are for a size from the tables. The window is in the middle of the screen.
    FromTable:
    asl a
    tax
    lda ScreenBits
    and #SCREEN_640_BIT
    bne HeightFor640
    ldy a:AlertHeights320,x
    bra HasHeight

    ;; The screen has 640 columns.
    HeightFor640:
    ldy a:AlertHeights640,x

    ;; Y has the height.
    HasHeight:
    phy
    lda #200
    sec
    sbc 1,s
    lsr a
    sta AlertTop
    clc
    adc 1,s
    sta AlertBottom
    pla
    lda ScreenBits
    and #SCREEN_640_BIT
    bne WidthFor640
    ldy a:AlertWidths320,x
    lda #320
    bra HasWidth

    ;; It has 640 columns.
    WidthFor640:
    ldy a:AlertWidths640,x
    lda #640

    ;; Y has the width, and A the screen's.
    HasWidth:
    phy
    sec
    sbc 1,s
    lsr a
    sta AlertLeft
    clc
    adc 1,s
    sta AlertRight
    pla

    ;; The rectangle is there.
    HasBox:
    ldy #PARAMETERS_POSITION + 6
    ldx #6

    ;; Copies it to the parameters.
    CopyPosition:
    lda AlertTop,x
    sta [AlertPointer],y
    dey
    dey
    dex
    dex
    bpl CopyPosition
    pha
    pha
    pei (AlertPointer + 2)
    pei (AlertPointer)
    ldx #TOOL_NEW_WINDOW
    jsl ToolDispatcher
    lda 1,s
    sta PortLow
    lda 3,s
    sta PortHigh
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    pei (AlertBlock + 2)
    pei (AlertBlock)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    jsr DrawAlert
    jsr WaitForButton
    sta AlertResult
    ldx #8

    ;; Frees the title of a button, if there is one.
    FreeTitle:
    lda ButtonTitles + 1,x
    beq NextTitle
    phx
    lda ButtonTitles + 2,x
    and #$00FF
    pha
    lda ButtonTitles,x
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    plx

    ;; The next one.
    NextTitle:
    dex
    dex
    dex
    dex
    bpl FreeTitle
    pei (PortHigh)
    pei (PortLow)
    ldx #TOOL_CLOSE_WINDOW
    jsl ToolDispatcher
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    lda #$FFFF - WINDOW_FLAG_KEEP_HIGHLIGHT
    jsr CallWindowGlobal
    lda AlertFlags
    and #ALERT_REFERENCE_KIND
    beq NoError
    cmp #ALERT_REFERENCE_HANDLE
    beq UnlockString
    pea $FFFF
    pea RESOURCE_ALERT
    pei (ReferenceHigh)
    pei (ReferenceLow)
    ldx #TOOL_RELEASE_RESOURCE
    jsl ToolDispatcher
    bra NoError

    ;; The string is the caller's block.
    UnlockString:
    ldy #HANDLE_ATTRIBUTES
    lda [ReferenceLow],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [ReferenceLow],y

    ;; There is no error.
    NoError:
    ldy #0

    ;; Moves the return addresses, and returns with the error in Y.
    End:
    lda ReturnHigh
    sta AlertFlags
    lda ReturnMiddle
    sta Substitutions + 2
    lda ReturnLow
    sta Substitutions
    tsc
    clc
    adc #$76
    tcs
    pld
    plb
    pla
    pla
    pla
    pla
    pla
    jsl DecrementBusyVector
    tya
    cmp #1
    rtl
.endproc

;; Gives the number of the next character of the alert's string as a digit.
;; Out: A = the digit's number
.proc NextDigit
    jsr NextCharacter
    sec
    sbc #'0'
    rts
.endproc

;; Gives the next character of the alert's string, and goes on to the one after it.
;; Out: A = the character
.proc NextCharacter
    lda [AlertWindow::AlertString]
    and #$00FF

    ;; Goes on to the character after this one.
    SkipCharacter:
    inc AlertWindow::AlertString
    bne Exit
    inc AlertWindow::AlertString + 2

    ;; Returns.
    Exit:
    rts
.endproc

;; Calls <WindowGlobal> with the bits in A.
.proc CallWindowGlobal
    pha
    pha
    ldx #TOOL_WINDOW_GLOBAL
    jsl ToolDispatcher
    pla
    rts
.endproc

;; Draws what is in an alert: the icon, the text and the buttons.
.proc DrawAlert
    ;; The handle of the text.
    CompiledText = $05

    ;; The record for the icon's pixels: the low word of the pointer to them.
    IconLow = $13

    ;; Its high word.
    IconBank = $15

    ;; The bytes of a line.
    IconBytes = $17

    ;; The icon's rectangle: its top.
    IconTop = $19

    ;; Its left side.
    IconLeft = $1B

    ;; Its bottom.
    IconBottom = $1D

    ;; Its right side.
    IconRight = $1F

    ;; The character that ends the titles of the buttons.
    LastCharacter = $21

    ;; The one between the text and them.
    Separator = $23

    ;; The handle of the control of the button that the Return key presses: its low word.
    DefaultLow = $39

    ;; Its high word.
    DefaultHigh = $3B

    ;; The rectangle of the text: its top. Later it is the length of a text, a count, or the space between buttons.
    TextTop = $6B

    ;; Its left side. Later it is the number of the last button.
    TextLeft = $6D

    ;; Its bottom. Later it is the width of a button.
    TextBottom = $6F

    ;; Its right side. Later it is the number of a button.
    TextRight = $71

    stz IconRight
    jsr NextDigit

    ; The digit 0 is for no icon.
    dec a
    bpl HasIcon
    brl CompileIt

    ;; The digit 1 is for an icon of the program's: the pointer to it, the bytes of a line, and its height.
    HasIcon:
    dec a
    bpl RomIcon
    lda [AlertWindow::AlertString]
    sta IconLow
    ldy #2
    lda [AlertWindow::AlertString],y
    sta IconBank
    iny
    iny
    lda [AlertWindow::AlertString],y
    tax
    iny
    iny
    lda [AlertWindow::AlertString],y
    tay
    lda AlertWindow::AlertString
    clc
    adc #8
    sta AlertWindow::AlertString
    bcc HasSize
    inc AlertWindow::AlertString + 2
    bra HasSize

    ;; The others are for one from <AlertIcons>.
    RomIcon:
    asl a
    tax
    lda #FIRMWARE_BANK >> 16
    sta IconBank
    lda a:AlertIcons,x
    cmp #CautionIcon & $FFFF
    bne HasImage
    ldy AlertWindow::ScreenBits - 1
    bpl HasImage
    lda #WideCautionIcon & $FFFF
    sta IconLow
    ldy a:IconHeights,x
    lda a:IconWidths,x
    tax
    dex
    dex
    bra HasSize

    ;; Loads the height and the bytes of a line.
    HasImage:
    sta IconLow
    ldy a:IconHeights,x
    lda a:IconWidths,x
    tax

    ;; Y has the height, and X the bytes of a line.
    HasSize:
    sty IconBottom
    stx IconBytes
    txa
    asl a
    ldx AlertWindow::ScreenBits - 1
    bpl DrawIcon
    asl a

    ;; Draws the icon near the window's top left corner.
    DrawIcon:
    sta IconRight
    stz IconTop
    stz IconLeft
    lda #AlertWindow::ScreenBits
    jsr PushEventRecord::PushPlace
    lda #IconTop
    jsr PushEventRecord::PushPlace
    lda #4
    ldx AlertWindow::ScreenBits - 1
    bpl HasColumn
    asl a

    ;; A has the column.
    HasColumn:
    pha
    pea 4
    pea 0
    ldx #TOOL_PP_TO_PORT
    jsl ToolDispatcher

    ;; Puts the substitution strings in the text and in the titles.
    CompileIt:
    ldy #0
    sep #%00100000
    .a8

    ; The accumulator has one byte for the search of the end of the text, and of the 0 after the titles.
    lda [AlertWindow::AlertString]

    ;; Looks for the character that ends the text.
    FindSeparator:
    iny
    cmp [AlertWindow::AlertString],y
    bne FindSeparator

    ;; Looks for the 0 after the titles.
    FindEnd:
    iny
    lda [AlertWindow::AlertString],y
    bne FindEnd
    rep #%00100000

    ;; Y has the length.
    HasLength:
    .a16
    iny
    pha
    pha
    lda AlertWindow::AlertFlags
    and #ALERT_PASCAL_STRINGS
    pha
    pei (AlertWindow::Substitutions + 2)
    pei (AlertWindow::Substitutions)
    pei (AlertWindow::AlertString + 2)
    pei (AlertWindow::AlertString)
    phy
    ldx #TOOL_COMPILE_TEXT
    jsl ToolDispatcher
    pla
    sta CompiledText
    pla
    sta CompiledText + 2
    ldy #HANDLE_ATTRIBUTES
    lda [CompiledText],y
    ora #ATTRIBUTE_LOCKED
    sta [CompiledText],y
    dey
    dey
    lda [CompiledText],y
    sta AlertWindow::AlertString + 2
    lda [CompiledText]
    sta AlertWindow::AlertString
    jsr NextCharacter
    sta Separator
    sta LastCharacter
    lda #ALERT_TEXT_BYTES
    jsr CopyPart
    ldx TextTop
    lda AlertWindow::AlertBottom
    sec
    sbc AlertWindow::AlertTop
    sta TextBottom
    lda AlertWindow::AlertRight
    sec
    sbc AlertWindow::AlertLeft
    sbc #8
    ldy AlertWindow::ScreenBits - 1
    bpl HasRight
    sbc #8

    ;; A has the right side.
    HasRight:
    sta TextRight
    lda #3
    sta TextTop
    lda IconRight
    clc
    adc #10
    ldy AlertWindow::ScreenBits - 1
    bpl HasLeft
    adc #10

    ;; A has the left side, right of the icon.
    HasLeft:
    sta TextLeft
    pei (AlertWindow::AlertPointer + 2)
    lda AlertWindow::AlertPointer
    inc a
    pha
    phx
    jsr PushTextBox
    pea 0
    ldx #TOOL_LE_TEXT_BOX2
    jsl ToolDispatcher
    pei (AlertWindow::AlertBlock + 2)
    pei (AlertWindow::AlertBlock)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ; The handles of the titles are 0 while they aren't there.
    stz AlertWindow::ButtonTitles + 1
    stz AlertWindow::ButtonTitles + 5
    stz AlertWindow::ButtonTitles + 9
    stz TextLeft
    sta LastCharacter

    ;; Copies the title of the next button to a block of its own.
    NextTitle:
    lda #ALERT_BUTTON_BYTES
    jsr CopyPart
    php
    lda TextLeft
    asl a
    asl a
    tax
    lda AlertWindow::AlertBlock
    sta AlertWindow::ButtonTitles,x
    lda AlertWindow::AlertBlock + 2
    sta AlertWindow::ButtonTitles + 2,x
    inc TextLeft
    plp
    bcc NextTitle
    dec TextLeft
    lda TextLeft
    sta TextTop
    stz TextBottom

    ;; Is this title wider than the ones before it?
    NextWidth:
    lda TextTop
    asl a
    asl a
    tax
    lda AlertWindow::ButtonTitles,x
    sta AlertWindow::AlertBlock
    lda AlertWindow::ButtonTitles + 1,x
    sta AlertWindow::AlertBlock + 1
    pha
    ldy #2
    lda [AlertWindow::AlertBlock],y
    pha
    lda [AlertWindow::AlertBlock]
    pha
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    pla
    cmp TextBottom
    bcc Narrower
    sta TextBottom

    ;; It isn't.
    Narrower:
    dec TextTop
    bpl NextWidth
    lda TextBottom
    clc
    ldy AlertWindow::ScreenBits - 1
    bpl For320
    adc #20
    cmp #60
    bcs HasButtonWidth
    lda #60
    bra HasButtonWidth

    ;; The screen has 320 columns. A button has at least a width of 30 there.
    For320:
    adc #10
    cmp #30
    bcs HasButtonWidth
    lda #30
    bra HasButtonWidth

    ;; A has the width of a button.
    HasButtonWidth:
    sta TextBottom
    stz TextTop
    lda AlertWindow::AlertRight
    sec
    sbc AlertWindow::AlertLeft
    ldx TextLeft

    ;; Is there room left between the buttons?
    SubtractWidth:
    sbc TextBottom
    bcc PlaceButtons
    dex
    bpl SubtractWidth
    ldx TextLeft
    bne NotOne
    lsr a
    bra HasSpace

    ;; There are two or three.
    NotOne:
    dex
    bne Three
    pha
    pha
    pha
    pea 3
    ldx #TOOL_U_DIVIDE
    jsl ToolDispatcher
    pla
    plx
    bra HasSpace

    ;; There are three.
    Three:
    lsr a
    lsr a

    ;; A has the space between them.
    HasSpace:
    sta TextTop

    ;; Puts the buttons at the bottom of the window.
    PlaceButtons:
    stz DefaultLow + 1
    lda AlertWindow::AlertBottom
    sec
    sbc AlertWindow::AlertTop
    sbc #5
    sta AlertWindow::AlertBottom
    sbc #13
    sta AlertWindow::AlertTop
    stz AlertWindow::AlertRight
    stz TextRight

    ;; Makes the control for the next button.
    NextButton:
    lda TextRight
    asl a
    asl a
    tax
    lda AlertWindow::ButtonTitles,x
    sta AlertWindow::AlertBlock
    lda AlertWindow::ButtonTitles + 2,x
    sta AlertWindow::AlertBlock + 2
    lda AlertWindow::AlertRight
    clc
    adc TextTop
    sta AlertWindow::AlertLeft
    adc TextBottom
    sta AlertWindow::AlertRight
    pha
    pha
    pei (AlertWindow::PortHigh)
    pei (AlertWindow::PortLow)
    lda #AlertWindow::AlertTop
    jsr PushEventRecord::PushPlace
    ldy #2
    lda [AlertWindow::AlertBlock],y
    pha
    lda [AlertWindow::AlertBlock]
    pha

    ; Bit 31 of a title's handle is the control's flag for the default button.
    lda AlertWindow::AlertBlock + 2
    rol a
    rol a
    and #1
    pha
    lda #0
    pha
    pha
    pha
    pha
    pha
    pha
    pei (TextRight)
    pha
    pha
    ldx #TOOL_NEW_CONTROL
    jsl ToolDispatcher
    pla
    plx
    ldy AlertWindow::AlertBlock + 2
    bpl GoOn
    sta DefaultLow
    stx DefaultHigh

    ;; Goes on with the next one.
    GoOn:
    inc TextRight
    lda TextLeft
    cmp TextRight
    bcs NextButton
    pei (AlertWindow::PortHigh)
    pei (AlertWindow::PortLow)
    ldx #TOOL_DRAW_CONTROLS
    jsl ToolDispatcher
    pei (CompiledText + 2)
    pei (CompiledText)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    rts
.endproc

;; Copies a part of the compiled text to a block of its own, with its length in front. <DrawAlert::TextTop> gets the
;; length too.
;; In: A = the size of the block
;; Out: carry = clear for the character that separates parts, and set for the last part
.proc CopyPart
    ;; The most characters that there is room for.
    MostCharacters = $01

    pha
    pha
    pha
    pea 0
    pha
    pea SYSTEM_USER
    pea BLOCK_LOCKED_FIXED
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    sta AlertWindow::AlertBlock
    pla
    sta AlertWindow::AlertBlock + 2
    jsr LoadAlertPointer
    inc AlertWindow::AlertPointer
    stz DrawAlert::TextTop
    pla
    dec a
    pha

    ;; The next character.
    NextOne:
    jsr NextCharacter
    cmp #CHARACTER_DEFAULT
    bne NotDefault
    lda AlertWindow::AlertBlock + 2
    ora #HANDLE_FLAG
    sta AlertWindow::AlertBlock + 2
    bra NextOne

    ;; Does it end the part?
    NotDefault:
    cmp DrawAlert::Separator
    beq Separated
    cmp DrawAlert::LastCharacter
    beq StoreLength
    sta [AlertWindow::AlertPointer]
    inc AlertWindow::AlertPointer
    inc DrawAlert::TextTop
    lda DrawAlert::TextTop
    cmp MostCharacters,s
    bcc NextOne

    ;; It does, and another one follows.
    Separated:
    clc

    ;; Stores the length.
    StoreLength:
    jsr LoadAlertPointer
    sep #%00110000

    ;; It is one byte.
    InBytes:
    .a8
    .i8
    lda DrawAlert::TextTop
    sta [AlertWindow::AlertPointer]
    rep #%00110000
    .a16
    .i16
    pla
    rts
.endproc

;; Loads the pointer to the block in <AlertWindow::AlertBlock>.
.proc LoadAlertPointer
    ldy #2
    lda [AlertWindow::AlertBlock],y
    sta AlertWindow::AlertPointer + 2
    lda [AlertWindow::AlertBlock]
    sta AlertWindow::AlertPointer
    rts
.endproc

;; Waits for the user to press one of the alert's buttons, or the Return key if there is a default button.
;; Out: A = the button's number
.proc WaitForButton
    ;; A task record.
    EventRecord = $3D

    lda #TASK_INFO | TASK_FIND_WINDOW | TASK_UPDATE
    sta EventRecord + TASK_MASK
    lda #TASK_CONTROLS
    sta EventRecord + TASK_MASK + 2

    ;; Gets the next event, and has <TaskMaster> do what is to be done for it.
    NextEvent:
    pha
    pea ALERT_EVENTS
    jsr PushEventRecord
    ldx #TOOL_TASK_MASTER
    jsl ToolDispatcher
    pla
    beq NextEvent
    cmp #FOUND_CONTROL
    bne CheckKey
    lda EventRecord + TASK_CONTROL
    ldx EventRecord + TASK_CONTROL + 2

    ;; A and X have the control's handle: its number is its long word for the program.
    GiveNumber:
    pha
    pha
    phx
    pha
    ldx #TOOL_GET_CTL_REF_CON
    jsl ToolDispatcher
    pla
    plx
    rts

    ;; Is it a key?
    CheckKey:
    cmp #EVENT_KEY
    beq IsKey
    cmp #EVENT_AUTO_KEY
    bne NextEvent

    ;; It is.
    IsKey:
    lda EventRecord + TASK_MESSAGE
    cmp #CHARACTER_RETURN
    bne NextEvent
    lda DrawAlert::DefaultLow + 1
    beq NextEvent
    pea PART_BUTTON
    pei (DrawAlert::DefaultHigh)
    pei (DrawAlert::DefaultLow)
    ldx #TOOL_HILITE_CONTROL
    jsl ToolDispatcher
    lda DrawAlert::DefaultLow
    ldx DrawAlert::DefaultHigh
    bra GiveNumber
.endproc

;; The routine that draws an alert's content for the Window Manager: it does nothing.
.proc DrawNothing
    rtl
.endproc

;; Pushes the pointer to <AlertWindow::AlertBlock>, under the return address. Nothing calls this.
.proc PushAlertBlock
    lda #AlertWindow::AlertBlock
    bra PushEventRecord::PushPlace
.endproc

;; Pushes the pointer to the rectangle of the text, under the return address.
.proc PushTextBox
    lda #DrawAlert::TextTop
    bra PushEventRecord::PushPlace
.endproc

;; Pushes the pointer to the task record, under the return address.
.proc PushEventRecord
    lda #WaitForButton::EventRecord

    ;; Pushes the pointer to the place A in the direct page. Other routines go on here.
    PushPlace:
    plx
    pea 0
    pha
    tdc
    clc
    adc 1,s
    sta 1,s
    phx
    rts
.endproc

;; The heights of an alert for the digits 1 to 9, on a screen of 320 columns.
AlertHeights320:
    .word 46, 62, 62, 90, 54, 62, 80, 108, 134

;; The ones on a screen of 640 columns.
AlertHeights640:
    .word 46, 54, 62, 72, 46, 54, 62, 72, 80

;; The widths on a screen of 320 columns.
AlertWidths320:
    .word 152, 176, 252, 252, 252, 300, 300, 300, 300

;; The ones on a screen of 640 columns.
AlertWidths640:
    .word 200, 228, 300, 352, 400, 452, 500, 552, 600

;; The icons for the digits 2 to 6.
AlertIcons:
    .word StopIcon, NoteIcon, CautionIcon, DiskIcon, SwapDisksIcon

;; Their heights.
IconHeights:
    .word 18, 18, 18, 19, 20

;; The bytes of a line of each.
IconWidths:
    .word 12, 12, 12, 12, 14

;; The icon that has the user stop: 18 lines of 12 bytes, with 2 dots in each for 320 columns, or 4 for 640.
StopIcon:
    .byte $FF, $FF, $FF, $00, $00, $00, $00, $00, $00, $FF, $FF, $FF
    .byte $FF, $FF, $F0, $00, $00, $00, $00, $00, $00, $0F, $FF, $FF
    .byte $FF, $FF, $00, $00, $00, $00, $FF, $00, $00, $00, $FF, $FF
    .byte $FF, $F0, $00, $00, $0F, $F0, $FF, $0F, $F0, $00, $0F, $FF
    .byte $FF, $00, $00, $FF, $0F, $F0, $FF, $0F, $F0, $00, $00, $FF
    .byte $F0, $00, $00, $FF, $0F, $F0, $FF, $0F, $F0, $00, $00, $0F
    .byte $00, $00, $00, $FF, $0F, $F0, $FF, $0F, $F0, $00, $00, $00
    .byte $00, $00, $00, $FF, $0F, $F0, $FF, $0F, $F0, $00, $00, $00
    .byte $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $F0, $0F, $F0, $00
    .byte $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $0F, $FF, $F0, $00
    .byte $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00, $00
    .byte $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $00, $00
    .byte $F0, $00, $00, $FF, $FF, $FF, $FF, $FF, $FF, $00, $00, $0F
    .byte $FF, $00, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00, $00, $FF
    .byte $FF, $F0, $00, $0F, $FF, $FF, $FF, $FF, $00, $00, $0F, $FF
    .byte $FF, $FF, $00, $00, $00, $00, $00, $00, $00, $00, $FF, $FF
    .byte $FF, $FF, $F0, $00, $00, $00, $00, $00, $00, $0F, $FF, $FF
    .byte $FF, $FF, $FF, $00, $00, $00, $00, $00, $00, $FF, $FF, $FF

;; The icon of a note: 18 lines of 12 bytes.
NoteIcon:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $0F, $F0, $00, $00, $FF, $FF, $FF, $F0, $00, $00
    .byte $0F, $FF, $0F, $F0, $00, $0F, $FF, $FF, $FF, $FF, $00, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $00, $F0, $F0, $00, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $0F, $0F, $00, $F0, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $F0, $00, $FF, $00, $F0, $0F, $0F, $F0, $00
    .byte $0F, $FF, $00, $00, $00, $FF, $FF, $FF, $FF, $FF, $F0, $00
    .byte $0F, $FF, $FF, $00, $00, $FF, $FF, $FF, $FF, $FF, $00, $00
    .byte $0F, $FF, $FF, $00, $0F, $FF, $FF, $FF, $FF, $F0, $00, $00
    .byte $0F, $F0, $00, $0F, $FF, $FF, $FF, $FF, $F0, $00, $00, $00
    .byte $0F, $FF, $FF, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $FF, $FF, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; The icon that warns the user: 18 lines of 12 bytes.
CautionIcon:
    .byte $FF, $FF, $FF, $FF, $FF, $00, $00, $FF, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $F0, $0F, $F0, $0F, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $00, $FF, $FF, $00, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $00, $FF, $FF, $00, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $F0, $0F, $F0, $0F, $F0, $0F, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $00, $FF, $00, $00, $FF, $00, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $00, $FF, $00, $00, $FF, $00, $FF, $FF, $FF
    .byte $FF, $FF, $F0, $0F, $FF, $00, $00, $FF, $F0, $0F, $FF, $FF
    .byte $FF, $FF, $F0, $0F, $FF, $00, $00, $FF, $F0, $0F, $FF, $FF
    .byte $FF, $FF, $00, $FF, $FF, $00, $00, $FF, $FF, $00, $FF, $FF
    .byte $FF, $F0, $0F, $FF, $FF, $F0, $0F, $FF, $FF, $F0, $0F, $FF
    .byte $FF, $F0, $0F, $FF, $FF, $F0, $0F, $FF, $FF, $F0, $0F, $FF
    .byte $FF, $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00, $FF
    .byte $F0, $0F, $FF, $FF, $FF, $F0, $0F, $FF, $FF, $FF, $F0, $0F
    .byte $F0, $0F, $FF, $FF, $FF, $00, $00, $FF, $FF, $FF, $F0, $0F
    .byte $00, $FF, $FF, $FF, $FF, $F0, $0F, $FF, $FF, $FF, $FF, $00
    .byte $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00
    .byte $F0, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $0F

;; That icon for a screen of 640 columns: 18 lines of 10 bytes.
WideCautionIcon:
    .byte $FF, $FF, $FF, $FC, $00, $00, $3F, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $C0, $00, $00, $03, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $00, $3F, $FC, $00, $FF, $FF, $FF
    .byte $FF, $FF, $FC, $00, $FF, $FF, $00, $3F, $FF, $FF
    .byte $FF, $FF, $F0, $03, $F0, $0F, $C0, $0F, $FF, $FF
    .byte $FF, $FF, $C0, $0F, $C0, $03, $F0, $03, $FF, $FF
    .byte $FF, $FF, $00, $3F, $C0, $03, $FC, $00, $FF, $FF
    .byte $FF, $FC, $00, $FF, $C0, $03, $FF, $00, $3F, $FF
    .byte $FF, $F0, $03, $FF, $C0, $03, $FF, $C0, $0F, $FF
    .byte $FF, $C0, $0F, $FF, $F0, $0F, $FF, $F0, $03, $FF
    .byte $FF, $00, $3F, $FF, $F0, $0F, $FF, $FC, $00, $FF
    .byte $FC, $00, $FF, $FF, $FC, $3F, $FF, $FF, $00, $3F
    .byte $F0, $03, $FF, $FF, $FF, $FF, $FF, $FF, $C0, $0F
    .byte $C0, $0F, $FF, $FF, $F0, $0F, $FF, $FF, $F0, $03
    .byte $00, $3F, $FF, $FF, $F0, $0F, $FF, $FF, $FC, $00
    .byte $00, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $00
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $C0, $00, $00, $00, $00, $00, $00, $00, $00, $03

;; The icon of a disk: 19 lines of 12 bytes.
DiskIcon:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $0F, $F0
    .byte $0F, $F0, $00, $00, $00, $00, $00, $00, $00, $00, $0F, $F0
    .byte $0F, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $FF, $F0
    .byte $0F, $FF, $FF, $00, $00, $00, $00, $00, $00, $FF, $FF, $F0
    .byte $0F, $FF, $FF, $00, $FF, $00, $00, $00, $00, $FF, $FF, $F0
    .byte $0F, $FF, $FF, $00, $FF, $00, $00, $00, $00, $FF, $FF, $F0
    .byte $0F, $FF, $FF, $00, $FF, $00, $00, $00, $00, $FF, $FF, $F0
    .byte $0F, $FF, $FF, $00, $FF, $00, $00, $00, $00, $FF, $FF, $F0
    .byte $F0, $FF, $FF, $00, $00, $00, $00, $00, $00, $FF, $FF, $F0
    .byte $FF, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00

;; The icon of two disks: 20 lines of 14 bytes.
SwapDisksIcon:
    .byte $FF, $FF, $FF, $FF, $F0, $00, $00, $00, $00, $00, $0F, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $FF, $0F, $FF, $FF, $FF, $FF, $FF, $F0, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $F0, $FF, $FF, $FF, $FF, $FF, $F0, $00, $00, $FF, $FF
    .byte $FF, $FF, $FF, $0F, $FF, $FF, $FF, $FF, $FF, $FF, $00, $0F, $FF, $FF
    .byte $FF, $FF, $FF, $0F, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $FF, $FF, $FF
    .byte $00, $00, $00, $00, $00, $00, $0F, $F0, $00, $00, $00, $00, $00, $00
    .byte $0F, $0F, $FF, $FF, $FF, $0F, $0F, $F0, $F0, $FF, $FF, $FF, $F0, $F0
    .byte $0F, $0F, $FF, $FF, $FF, $0F, $0F, $F0, $F0, $FF, $FF, $FF, $F0, $F0
    .byte $0F, $0F, $FF, $FF, $FF, $0F, $0F, $F0, $F0, $FF, $FF, $FF, $F0, $F0
    .byte $0F, $00, $00, $00, $00, $0F, $0F, $F0, $F0, $00, $00, $00, $00, $F0
    .byte $0F, $FF, $FF, $FF, $FF, $FF, $0F, $F0, $FF, $FF, $FF, $FF, $FF, $F0
    .byte $0F, $F0, $00, $00, $0F, $FF, $0F, $F0, $FF, $00, $00, $00, $FF, $F0
    .byte $0F, $F0, $F0, $00, $0F, $FF, $0F, $F0, $FF, $0F, $00, $00, $FF, $F0
    .byte $0F, $F0, $F0, $00, $0F, $FF, $0F, $F0, $FF, $0F, $00, $00, $FF, $F0
    .byte $F0, $00, $00, $00, $00, $00, $0F, $FF, $00, $00, $00, $00, $00, $00
    .byte $FF, $FF, $FF, $0F, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $FF, $FF, $FF
    .byte $FF, $FF, $F0, $00, $FF, $FF, $FF, $FF, $FF, $FF, $F0, $FF, $FF, $FF
    .byte $FF, $FF, $00, $00, $0F, $FF, $FF, $FF, $FF, $FF, $0F, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $0F, $FF, $FF, $FF, $FF, $FF, $F0, $FF, $FF, $FF, $FF
    .byte $FF, $FF, $FF, $F0, $00, $00, $00, $00, $00, $0F, $FF, $FF, $FF, $FF

;; ErrorWindow: shows an alert for an error, with its string from the system's resource file, or with the string for
;; others, which gets the error's number. The caller's result is the button's number.
;;
;; For an error without a string of its own, the call then releases a resource that isn't loaded, and not the other
;; string. The carry is set also without an error. These are bugs of Apple's.
;; Out: A = 0, or an error, carry = set
.proc ErrorWindow
    ;; The four digits of the error's number, with a 0 after them.
    ErrorDigits = $03

    ;; The 0.
    ErrorEnd = $07

    ;; The handle of the string.
    ErrorBlock = $09

    ;; The return addresses, which move over the parameters.
    ReturnLow = $0D

    ;; The next word of them.
    ReturnMiddle = $0F

    ;; Their last word.
    ReturnHigh = $11

    ;; The error.
    ErrorNumber = $13

    ;; The pointer to the substitution string: its low word.
    SubstitutionLow = $15

    ;; Its high word.
    SubstitutionHigh = $17

    ;; The kind of that string: 0 for one that a 0 ends, and 1 for one with a length byte.
    StringKind = $19

    ;; The caller's result.
    ErrorResult = $1B

    jsl IncrementBusyVector
    lda #0
    pha
    pha
    pha
    pha
    pha
    phd
    tsc
    tcd

    ; The parameters for <AlertWindow> are on the stack before the string is loaded.
    pha
    lda StringKind
    pha
    pea 0
    tdc
    clc
    adc #SubstitutionLow
    pha
    pha
    pha
    pea RESOURCE_ERROR
    pea ERROR_RESOURCE_HIGH
    lda ErrorNumber
    pha
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    bcc HasString
    tax
    pla
    pla
    pla
    pla
    pla
    pla
    pha
    pha
    lda ErrorNumber
    pha
    ldx #TOOL_HEX_IT
    jsl ToolDispatcher
    pla
    sta ErrorDigits
    pla
    sta ErrorDigits + 2
    lda #0
    sta SubstitutionHigh
    tdc
    clc
    adc #ErrorDigits
    sta SubstitutionLow
    pha
    lda #0
    pha
    pea 0
    tdc
    clc
    adc #SubstitutionLow
    pha
    pha
    pha
    pea RESOURCE_ERROR
    pea ERROR_RESOURCE_HIGH
    lda #ERROR_RESOURCE_OTHER
    pha
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    bcc HasString
    tax
    pla
    pla
    pla
    pla
    pla
    pla
    bra End

    ;; The string is there: locks it, and shows the alert.
    HasString:
    pla
    sta ErrorBlock
    pla
    sta ErrorBlock + 2
    ldy #HANDLE_ATTRIBUTES
    lda [ErrorBlock],y
    ora #ATTRIBUTE_LOCKED
    sta [ErrorBlock],y
    ldy #2
    lda [ErrorBlock],y
    pha
    lda [ErrorBlock]
    pha
    ldx #TOOL_ALERT_WINDOW
    jsl ToolDispatcher
    tax
    pla
    sta ErrorResult
    ldy #HANDLE_ATTRIBUTES
    lda [ErrorBlock],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [ErrorBlock],y
    phx
    pea 3
    pea RESOURCE_ERROR
    pea ERROR_RESOURCE_HIGH
    lda ErrorNumber
    pha
    ldx #TOOL_RELEASE_RESOURCE
    jsl ToolDispatcher
    plx

    ;; Moves the return addresses, and returns with the error in X.
    End:
    lda ReturnHigh
    sta StringKind
    lda ReturnMiddle
    sta SubstitutionHigh
    lda ReturnLow
    sta SubstitutionLow
    pld
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    pla
    phx
    jsl DecrementBusyVector
    pla
    cmp #0
    rtl
.endproc
