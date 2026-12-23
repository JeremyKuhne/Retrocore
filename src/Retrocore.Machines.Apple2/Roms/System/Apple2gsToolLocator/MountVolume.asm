; retrocore: style=strict
;; The Tool Locator's dialog that asks for a disk, on the Super Hi-Res screen and on the text screen
;; ($CC4E-$D300). Two buttons are for Return and for Escape.

;; TLMountVolume: shows the dialog on the Super Hi-Res screen until a button or a key ends it. Without the memory for
;; that it shows <TLTextMountVolume>'s.
;; Out: A = 0, carry = clear
.proc TLMountVolume
    ;; The handle of the block for the image under the dialog.
    ImageHandle = $01

    ;; The event's record: its kind.
    EventKind = $05

    ;; Its message, and the time.
    EventMessage = $07

    ;; Where the mouse is.
    EventPlace = $0F

    ;; Its modifiers.
    EventModifiers = $13

    ;; The bytes of the image.
    ImageSize = $19

    ;; The handle of the block for the dialog's port.
    PortHandle = $1D

    ;; The port's address.
    Port = $21

    ;; The location of the kept image, for <Apple2gsToolbox:PaintPixels>: the port's kind of pixels.
    KeptImage = $25

    ;; The address of its pixels.
    KeptPixels = $27

    ;; The bytes of a line.
    KeptRowSize = $2B

    ;; Its rectangle, <MountBounds>.
    KeptBounds = $2D

    ;; The dialog's rectangle on the screen: top, left, bottom and right.
    Frame = $35

    ;; The second line around it.
    InnerFrame = $3D

    ;; The rectangle of the button that is being drawn or tracked.
    Button = $45

    ;; Not 0 while the button is drawn as pressed.
    IsPressed = $4D

    ;; 1 for the button of Return, and 2 for the one of Escape.
    ButtonNumber = $4F

    ;; The text of the button for Escape.
    EscapeText = $59

    ;; The text of the button for Return.
    ReturnText = $5D

    ;; The dialog's second line.
    SecondLine = $61

    ;; The dialog's first line.
    FirstLine = $65

    ;; Where the dialog is.
    Top = $69

    ;; The same from the left.
    Left = $6B

    ;; The number of the button, for the caller.
    Result = $6D

    phd
    tsc
    sec
    sbc #MOUNT_FRAME
    tcs
    tcd
    phb
    phk
    plb
    jsl IncrementBusyVector
    pha
    pha
    ldx #TOOL_GET_PORT
    jsl ToolDispatcher
    lda #MOUNT_PORT_SIZE
    ldx #ATTRIBUTE_LOCKED | ATTRIBUTE_FIXED
    jsr NewBlock::WithAttributes
    bcc HavePort
    brl WithoutMemory

    ;; Opens a port, for its kind of pixels.
    HavePort:
    sta PortHandle
    stx PortHandle + 2
    lda [PortHandle]
    sta Port
    ldy #HANDLE_ADDRESS + 2
    lda [PortHandle],y
    sta Port + 2
    pei (Port + 2)
    pei (Port)
    ldx #TOOL_OPEN_PORT
    jsl ToolDispatcher
    bcc IsOpen
    brl WithoutPort

    ;; Finds the size of the image.
    IsOpen:
    lda [Port]
    sta KeptImage
    and #PORT_IMAGE_640
    beq Wide320
    lda #MOUNT_ROW_SIZE_640
    sta KeptRowSize
    lda #MOUNT_IMAGE_SIZE_640
    bra HaveSizes

    ;; It has 320 pixels a line.
    Wide320:
    lda #MOUNT_ROW_SIZE_320
    sta KeptRowSize
    lda #MOUNT_IMAGE_SIZE_320

    ;; Makes the rectangles.
    HaveSizes:
    sta ImageSize
    stz ImageSize + 2
    ldy #MountBounds & $FFFF
    ldx #KeptBounds
    jsr CopyRectangle
    lda Left
    sta Frame + 2
    sta InnerFrame + 2
    clc
    adc #MOUNT_WIDTH
    sta Frame + 6
    sta InnerFrame + 6
    lda Top
    sta Frame
    sta InnerFrame
    clc
    adc #MOUNT_HEIGHT
    sta Frame + 4
    sta InnerFrame + 4
    lda #InnerFrame
    jsr PushAddress
    jsr IsPort640
    beq Inset320
    pea 4
    bra Inset

    ;; A pixel is twice as wide here.
    Inset320:
    pea 2

    ;; Makes the second line's rectangle.
    Inset:
    pea 2
    ldx #TOOL_INSET_RECT
    jsl ToolDispatcher
    lda ImageSize
    ldx #ATTRIBUTE_LOCKED
    jsr NewBlock::WithAttributes
    bcc HaveImage
    brl WithoutImage

    ;; Keeps the image under the dialog.
    HaveImage:
    sta ImageHandle
    stx ImageHandle + 2
    lda [ImageHandle]
    sta KeptPixels
    ldy #HANDLE_ADDRESS + 2
    lda [ImageHandle],y
    sta KeptPixels + 2
    ldx #TOOL_HIDE_CURSOR
    jsl ToolDispatcher
    pea 0
    pea 0
    pea 0
    pea FIRMWARE_BANK >> 16
    pea MountBounds
    lda #Frame
    jsr PushAddress
    lda #KeptImage
    jsr PushAddress
    pei (Port + 2)
    pei (Port)
    jsr PaintFromStack
    ldx #TOOL_SHOW_CURSOR
    jsl ToolDispatcher

    ; Draws the dialog's box, with a line and a second one in it.
    lda #Frame
    jsr PushAddress
    ldx #TOOL_ERASE_RECT
    jsl ToolDispatcher
    jsr IsPort640
    beq Pen320
    pea 2
    bra HavePen

    ;; A pixel is twice as wide here.
    Pen320:
    pea 1

    ;; Draws the lines.
    HavePen:
    pea 1
    ldx #TOOL_SET_PEN_SIZE
    jsl ToolDispatcher
    lda #Frame
    jsr PushAddress
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher
    lda #InnerFrame
    jsr PushAddress
    ldx #TOOL_FRAME_RECT
    jsl ToolDispatcher

    ; The texts and the buttons have their places from the dialog's corner.
    lda #Frame
    jsr PushAddress
    ldx #TOOL_SET_PORT_RECT
    jsl ToolDispatcher
    pea 0
    pea 0
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher
    jsr DrawMountTexts
    jsr WaitForButton
    sta Result

    ; Puts the image back.
    pei (Port + 2)
    pei (Port)
    ldx #TOOL_INIT_PORT
    jsl ToolDispatcher
    pea 0
    pea 0
    pea 0
    lda #Frame
    jsr PushAddress
    pea FIRMWARE_BANK >> 16
    pea MountBounds
    pei (Port + 2)
    pei (Port)
    lda #KeptImage
    jsr PushAddress
    jsr PaintFromStack
    pei (ImageHandle + 2)
    pei (ImageHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher

    ;; Gives the program its port, which the call has kept on the stack, and ends the call.
    Finish:
    ldx #TOOL_SET_PORT
    jsl ToolDispatcher
    jsr CloseMountPort
    jsr DisposeMountPort
    plb
    tsc
    clc
    adc #MOUNT_FRAME
    tcs
    ldy #MOUNT_PARAMETERS
    ldx #0
    pld
    jml ToBusyStrip

    ;; There is no memory for the image. A bug of Apple's: from here on the port is closed and its block disposed of
    ;; now, and again at <Finish>. Without the block, that takes whatever is in these variables.
    WithoutImage:
    jsr CloseMountPort

    ;; The port doesn't open.
    WithoutPort:
    jsr DisposeMountPort

    ;; Uses the text screen instead.
    WithoutMemory:
    pha
    pei (FirstLine + 2)
    pei (FirstLine)
    pei (SecondLine + 2)
    pei (SecondLine)
    pei (ReturnText + 2)
    pei (ReturnText)
    pei (EscapeText + 2)
    pei (EscapeText)
    ldx #TOOL_TL_TEXT_MOUNT_VOLUME
    jsl ToolDispatcher
    pla
    sta Result
    bra Finish
.endproc

;; Closes the dialog's port.
.proc CloseMountPort
    pei (TLMountVolume::Port + 2)
    pei (TLMountVolume::Port)
    ldx #TOOL_CLOSE_PORT
    jsl ToolDispatcher
    rts
.endproc

;; Disposes of the port's block.
.proc DisposeMountPort
    pei (TLMountVolume::PortHandle + 2)
    pei (TLMountVolume::PortHandle)
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    rts
.endproc

;; Calls <Apple2gsToolbox:PaintPixels> with a record of parameters that is on the stack, and takes it off.
;; In: S = the record, 22 bytes
.proc PaintFromStack
    tsc
    pea 0
    clc
    adc #3
    pha
    ldx #TOOL_PAINT_PIXELS
    jsl ToolDispatcher
    ply
    tsc
    clc
    adc #22
    tcs
    phy
    rts
.endproc

;; Puts the address of a variable of <TLMountVolume> on the stack.
;; In: A = its place in the direct page
;; Out: S = the address, four bytes
.proc PushAddress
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

;; Tests the port's kind of pixels.
;; Out: zero = clear for 640 pixels a line
.proc IsPort640
    lda [TLMountVolume::Port]
    and #$0080
    rts
.endproc

;; Waits until a button or a key ends the dialog.
;; Out: A = the number of the button
.proc WaitForButton
    lda #MOUNT_EVENTS
    jsr GetMountEvent
    beq WaitForButton
    lda TLMountVolume::EventKind
    asl a
    tax
    jsr (MountEventRoutines,x)
    bcc WaitForButton
    rts
.endproc

;; The routine for each kind of event. It gives a set carry and the button's number to end the dialog.
MountEventRoutines:
    .word TrackMountButtons::IgnoreMountEvent, TrackMountButtons
    .word TrackMountButtons::IgnoreMountEvent, ReadMountKey
    .word TrackMountButtons::IgnoreMountEvent, ReadMountKey
    .word TrackMountButtons::IgnoreMountEvent, TrackMountButtons::IgnoreMountEvent
    .word TrackMountButtons::IgnoreMountEvent, TrackMountButtons::IgnoreMountEvent
    .word PassMountEvent

;; Gets an event.
;; In: A = the kinds of events, as a mask
;; Out: zero = set when there is none
.proc GetMountEvent
    pha
    pha
    lda #TLMountVolume::EventKind
    jsr PushAddress
    ldx #TOOL_GET_OS_EVENT
    jsl ToolDispatcher
    pla
    rts
.endproc

;; Gives a desk accessories' event to `SystemEvent`.
;; Out: carry = clear
.proc PassMountEvent
    pha
    ldx #TLMountVolume::EventKind + 14

    ;; Copies a word of the event to the stack, from the last one.
    CopyWord:
    lda 0,x
    pha
    dex
    dex
    cpx #TLMountVolume::EventKind - 2
    bne CopyWord
    ldx #TOOL_SYSTEM_EVENT
    jsl ToolDispatcher
    pla
    clc
    rts
.endproc

;; Follows the mouse from a click on a button until its own button goes up.
;; Out: A = the number of the button, carry = set when it goes up in the button
;; Entry:
;;   IgnoreMountEvent = ends nothing, for the other events
.proc TrackMountButtons
    lda #TLMountVolume::EventPlace
    jsr PushAddress
    ldx #TOOL_GLOBAL_TO_LOCAL
    jsl ToolDispatcher
    lda #ReturnButtonBounds & $FFFF
    jsr IsMouseInRomButton
    bne InReturn
    lda #EscapeButtonBounds & $FFFF
    jsr IsMouseInRomButton
    bne InEscape

    ;; Goes on.
    IgnoreMountEvent:
    clc
    rts

    ;; It is the button for Return.
    InReturn:
    ldy #ReturnButtonBounds & $FFFF
    lda #1
    bra HaveButton

    ;; It is the button for Escape.
    InEscape:
    ldy #EscapeButtonBounds & $FFFF
    lda #2

    ;; Keeps its number and its rectangle.
    HaveButton:
    sta TLMountVolume::ButtonNumber
    ldx #TLMountVolume::Button
    jsr CopyRectangle

    ;; Draws it as pressed.
    Press:
    lda #$8000
    sta TLMountVolume::IsPressed
    jsr DrawPressedButton

    ;; Is the mouse's button still down?
    NextLook:
    pha
    pea 0
    ldx #TOOL_WAIT_MOUSE_UP
    jsl ToolDispatcher
    pla
    beq IsUp
    lda #TLMountVolume::EventPlace
    jsr PushAddress
    ldx #TOOL_GET_MOUSE
    jsl ToolDispatcher
    lda #TLMountVolume::Button
    jsr IsMouseInButton
    beq Outside
    lda TLMountVolume::IsPressed
    beq Press
    bra NextLook

    ;; The mouse is out of it.
    Outside:
    lda TLMountVolume::IsPressed
    bne Release
    bra NextLook

    ;; Draws it as not pressed.
    Release:
    lda #0
    sta TLMountVolume::IsPressed
    jsr DrawButton
    bra NextLook

    ;; The mouse's button is up.
    IsUp:
    lda TLMountVolume::IsPressed
    beq Nothing
    jsr DrawButton
    lda TLMountVolume::ButtonNumber
    sec
    rts

    ;; It went up outside, which ends nothing.
    Nothing:
    clc
    rts
.endproc

;; Tests if the mouse is in a rectangle of the direct page.
;; In: A = the rectangle's place
;; Out: zero = clear when it is
;; Entry:
;;   Test = the parameters are on the stack, and the caller's A below them
.proc IsMouseInButton
    pha
    lda #TLMountVolume::EventPlace
    jsr PushAddress
    lda 5,s
    jsr PushAddress

    ;; Tests it.
    Test:
    ldx #TOOL_PT_IN_RECT
    jsl ToolDispatcher
    pla
    rts
.endproc

;; Tests if the mouse is in a rectangle of this bank.
;; In: A = the rectangle's address
;; Out: zero = clear when it is
.proc IsMouseInRomButton
    pha
    lda #TLMountVolume::EventPlace
    jsr PushAddress
    lda 5,s
    pea FIRMWARE_BANK >> 16
    pha
    bra IsMouseInButton::Test
.endproc

;; Draws a button as pressed: white on black.
;; In: TLMountVolume::ButtonNumber = the button, TLMountVolume::Button = its rectangle
.proc DrawPressedButton
    jsr PushButton
    ldx #TOOL_PAINT_R_RECT
    jsl ToolDispatcher
    pea 15
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    pea 0
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    lda TLMountVolume::ButtonNumber
    jsr DrawButtonText
    rts
.endproc

;; Draws a button: black on white, with a line around it.
;; In: TLMountVolume::ButtonNumber = the button, TLMountVolume::Button = its rectangle
.proc DrawButton
    jsr PushButton
    ldx #TOOL_ERASE_R_RECT
    jsl ToolDispatcher
    jsr PushButton
    ldx #TOOL_FRAME_R_RECT
    jsl ToolDispatcher
    pea 0
    ldx #TOOL_SET_FORE_COLOR
    jsl ToolDispatcher
    pea 15
    ldx #TOOL_SET_BACK_COLOR
    jsl ToolDispatcher
    lda TLMountVolume::ButtonNumber
    jsr DrawButtonText
    rts
.endproc

;; Puts the parameters for a round rectangle on the stack: the button's address, and the size of its corners.
;; Out: S = the parameters, eight bytes
.proc PushButton
    ply
    lda #TLMountVolume::Button
    jsr PushAddress
    pea 20
    pea 10
    phy
    rts
.endproc

;; Draws a button's text in the middle of it.
;; In: A = the button's number
.proc DrawButtonText
    cmp #1
    bne ForEscape
    pha
    pei (TLMountVolume::ReturnText + 2)
    pei (TLMountVolume::ReturnText)
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    lda #MOUNT_BUTTON_WIDTH
    sec
    sbc 1,s
    lsr a
    clc
    adc a:ReturnButtonBounds + 2
    sta 1,s
    pea MOUNT_BUTTON_TEXT_LINE
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    pei (TLMountVolume::ReturnText + 2)
    pei (TLMountVolume::ReturnText)
    ldx #TOOL_DRAW_STRING
    jsl ToolDispatcher
    rts

    ;; It is the button for Escape.
    ForEscape:
    pha
    pei (TLMountVolume::EscapeText + 2)
    pei (TLMountVolume::EscapeText)
    ldx #TOOL_STRING_WIDTH
    jsl ToolDispatcher
    lda #MOUNT_BUTTON_WIDTH
    sec
    sbc 1,s
    lsr a
    clc
    adc a:EscapeButtonBounds + 2
    sta 1,s
    pea MOUNT_BUTTON_TEXT_LINE
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    pei (TLMountVolume::EscapeText + 2)
    pei (TLMountVolume::EscapeText)
    ldx #TOOL_DRAW_STRING
    jsl ToolDispatcher
    rts
.endproc

;; Takes a key: Return and Escape press a button.
;; Out: A = the number of the button, carry = set for one of them
.proc ReadMountKey
    lda TLMountVolume::EventMessage
    cmp #KEY_RETURN
    beq IsReturn
    cmp #KEY_ESCAPE
    beq IsEscape
    clc
    rts

    ;; It is Return.
    IsReturn:
    lda #1
    sta TLMountVolume::ButtonNumber
    ldy #ReturnButtonBounds & $FFFF

    ;; Draws the button as pressed, and then as it was.
    Flash:
    ldx #TLMountVolume::Button
    jsr CopyRectangle
    jsr DrawPressedButton
    jsr DrawButton
    lda TLMountVolume::ButtonNumber
    sec
    rts

    ;; It is Escape.
    IsEscape:
    lda #2
    sta TLMountVolume::ButtonNumber
    ldy #EscapeButtonBounds & $FFFF
    bra Flash
.endproc

;; Draws the two lines and the two buttons.
.proc DrawMountTexts
    pea 15
    pea 15
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    pei (TLMountVolume::FirstLine + 2)
    pei (TLMountVolume::FirstLine)
    ldx #TOOL_DRAW_STRING
    jsl ToolDispatcher
    pea 15
    pea 30
    ldx #TOOL_MOVE_TO
    jsl ToolDispatcher
    pei (TLMountVolume::SecondLine + 2)
    pei (TLMountVolume::SecondLine)
    ldx #TOOL_DRAW_STRING
    jsl ToolDispatcher
    lda #1
    ldy #ReturnButtonBounds & $FFFF
    jsr DrawMountButton
    lda #2
    ldy #EscapeButtonBounds & $FFFF
    ; Falls into <DrawMountButton>.
.endproc

;; Draws a button.
;; In: A = its number, Y = the address of its rectangle
.proc DrawMountButton
    sta TLMountVolume::ButtonNumber
    ldx #TLMountVolume::Button
    jsr CopyRectangle
    jmp DrawButton
.endproc

;; Copies a rectangle of this bank to the direct page.
;; In: Y = its address, X = the place in the direct page
.proc CopyRectangle
    lda a:0,y
    sta 0,x
    lda a:2,y
    sta 2,x
    lda a:4,y
    sta 4,x
    lda a:6,y
    sta 6,x
    rts
.endproc

;; The dialog's rectangle from its corner: top, left, bottom and right.
MountBounds:
    .word 0, 0, MOUNT_HEIGHT, MOUNT_WIDTH

;; The rectangle of the button for Escape.
EscapeButtonBounds:
    .word 43, 15, 56, 130

;; The rectangle of the button for Return.
ReturnButtonBounds:
    .word 43, 150, 56, 265

;; TLTextMountVolume: shows the dialog on the text screen, and puts the screen back after it.
;; Out: A = 0, carry = clear
.proc TLTextMountVolume
    ;; The text of the button for Escape, with its length.
    EscapeText = $09

    ;; The text of the button for Return.
    ReturnText = $0D

    ;; The dialog's second line.
    SecondLine = $11

    ;; The dialog's first line.
    FirstLine = $15

    ;; The number of the button, for the caller.
    Result = $19

    phd
    tsc
    tcd
    phb
    phk
    plb
    pha
    pha
    ldx #TOOL_SAVE_TEXT_STATE
    jsl ToolDispatcher
    lda l:CharacterOutVector
    pha
    lda l:KeyInVector
    pha
    jsl IncrementBusyVector
    pea 0
    pea 0
    pea 3
    ldx #TOOL_SET_OUTPUT_DEVICE
    jsl ToolDispatcher
    pea 0
    pea 0
    pea 3
    ldx #TOOL_SET_INPUT_DEVICE
    jsl ToolDispatcher
    pea $00FF
    pea 0
    ldx #TOOL_SET_OUT_GLOBALS
    jsl ToolDispatcher
    pea 1
    ldx #TOOL_INIT_TEXT_DEV
    jsl ToolDispatcher
    pea FIRMWARE_BANK >> 16
    pea MountTop
    jsl FIRMWARE_BANK + WriteCText
    jsr DrawMountEdge
    pea ' '
    ldx #TOOL_WRITE_CHAR
    jsl ToolDispatcher

    ; The left and the right sides of ten lines.
    lda #MOUNT_TEXT_LINES

    ;; Draws the sides of a line. A = the lines after it.
    NextSide:
    pha
    sep #%00110000
    .a8
    .i8
    lda #MOUNT_TEXT_RIGHT
    sta l:CursorColumn
    rep #%00110000
    .a16
    .i16
    pea FIRMWARE_BANK >> 16
    pea MountSide
    jsl FIRMWARE_BANK + WriteCText
    pla
    dec a
    bpl NextSide
    sep #%00110000
    .a8
    .i8

    ; The cursor goes back to the left.
    lda #0
    sta l:CursorColumn
    sta l:CursorColumn80
    rep #%00110000
    .a16
    .i16
    jsr DrawMountEdge
    pea $00FF
    pea $0080
    ldx #TOOL_SET_OUT_GLOBALS
    jsl ToolDispatcher

    ; The two lines and the texts of the buttons.
    ldy #6
    ldx #3
    jsr SetTextPlace
    lda FirstLine + 2
    pha
    lda FirstLine
    pha
    jsl FIRMWARE_BANK + WriteTextLine
    ldy #9
    ldx #3
    jsr SetTextPlace
    lda SecondLine + 2
    pha
    lda SecondLine
    pha
    jsl FIRMWARE_BANK + WriteTextLine
    ldy #13
    ldx #3
    jsr SetTextPlace
    lda EscapeText + 2
    pha
    lda EscapeText
    pha
    jsl FIRMWARE_BANK + WriteTextLine
    lda [ReturnText]
    and #$00FF
    pha
    lda #MOUNT_TEXT_RIGHT - 1
    sbc 1,s
    tax
    pla
    ldy #13
    jsr SetTextPlace
    lda ReturnText + 2
    pha
    lda ReturnText
    pha
    jsl FIRMWARE_BANK + WriteTextLine

    ;; Waits for an event, or for a key when the Event Manager has none.
    NextEvent:
    lda #MOUNT_EVENTS
    jsr GetTextEvent
    bcs NoEvents
    beq NextEvent
    lda l:ScratchKind
    cmp #EVENT_KEY_DOWN
    beq IsKey
    cmp #EVENT_AUTO_KEY
    beq IsKey
    cmp #EVENT_DESK_ACCESSORY
    bne NextEvent
    pha
    ldx #14

    ;; Gives a desk accessories' event to `SystemEvent`. Copies a word of it to the stack.
    CopyWord:
    lda l:ScratchKind,x
    pha
    dex
    dex
    bpl CopyWord
    ldx #TOOL_SYSTEM_EVENT
    jsl ToolDispatcher
    pla
    bra NextEvent

    ;; It has the key.
    IsKey:
    lda l:ScratchMessage
    bra TestKey

    ;; The Event Manager gives an error, as when it isn't started: reads the keyboard.
    NoEvents:
    sep #%00110000
    .a8
    .i8
    lda SLOW_BANK + Keyboard
    bpl HaveKey
    sta SLOW_BANK + KeyboardStrobe

    ;; A has bit 7 set for a key.
    HaveKey:
    rep #%00110000
    .a16
    .i16
    bpl NextEvent
    and #$7F

    ;; Is it one of the two?
    TestKey:
    cmp #KEY_RETURN
    bne NotReturn
    lda #1
    bra Finish

    ;; It isn't Return.
    NotReturn:
    cmp #KEY_ESCAPE
    bne NextEvent
    lda #2

    ;; Puts the screen back.
    Finish:
    sta Result
    pea 1
    ldx #TOOL_INIT_TEXT_DEV
    jsl ToolDispatcher
    pla
    sta l:KeyInVector
    pla
    sta l:CharacterOutVector
    ldx #TOOL_RESTORE_TEXT_STATE
    jsl ToolDispatcher
    plb
    ldy #MOUNT_TEXT_PARAMETERS
    ldx #0
    pld
    jml ToBusyStrip
.endproc

;; Has the Monitor's text be normal.
;; Entry:
;;   SetMask = takes the mask in A, 8 bits wide
.proc SetNormalText
    sep #%00110000
    .a8
    .i8
    lda #$FF

    ;; Sets the mask.
    SetMask:
    sta l:InverseMask
    rep #%00110000
    .a16
    .i16
    rts
.endproc

;; Has the Monitor's text be inverse.
.proc SetInverseText
    sep #%00110000
    .a8
    .i8
    lda #$7F
    bra SetNormalText::SetMask
.endproc
.a16
.i16

;; Writes a line of inverse spaces, the dialog's top or bottom.
.proc DrawMountEdge
    jsr SetInverseText
    pea FIRMWARE_BANK >> 16
    pea MountEdge
    jsl FIRMWARE_BANK + WriteCText
    jsr SetNormalText
    rts
.endproc

;; Writes a text that ends with a 0, through `WriteCString`.
;; In: S = the return address, three bytes, then the text's address, four bytes
;; Out: S = without the text's address
.proc WriteCText
    ldx #$200C
    jsl ToolDispatcherFromGlue
    rtl
.endproc

;; Writes a text with its length and ends the line, through `WriteLine`.
;; In: S = the return address, three bytes, then the text's address, four bytes
;; Out: S = without the text's address
.proc WriteTextLine
    ldx #$1A0C
    jsl ToolDispatcherFromGlue
    rtl
.endproc

;; Gets an event into <ScratchKind>.
;; In: A = the kinds of events, as a mask
;; Out: zero = set when there is none, carry = set for an error
.proc GetTextEvent
    pha
    pha
    pea ScratchKind >> 16
    pea ScratchKind & $FFFF
    ldx #TOOL_GET_OS_EVENT
    jsl ToolDispatcher
    pla
    rts
.endproc

;; The dialog's top and its bottom.
MountEdge:
    .byte "                                        ", 0

;; Its right side, and the left side of the next line.
MountSide:
    .byte "  ", 0

;; A text that nothing in the ROM uses.
MountMark:
    .byte "Z_", 0

;; A control character for 40 columns, and the empty lines above the dialog.
MountTop:
    .byte $11, KEY_RETURN, KEY_RETURN, KEY_RETURN, KEY_RETURN, 0

;; Puts the Monitor's cursor at a place.
;; In: X = the column, Y = the row
.proc SetTextPlace
    sep #%00110000
    .a8
    .i8
    txa
    sta l:CursorColumn
    tya
    sta l:CursorRow
    rep #%00110000
    .a16
    .i16
    lda #0
    pha
    pha
    pha
    pha
    pha
    pha
    pha
    pea BASE_ROW_ENTRY
    ldx #TOOL_FW_ENTRY
    jsl ToolDispatcher
    pla
    pla
    pla
    pla
    rts
.endproc

;; Allocates a block for the dialog.
;; Out: A = the handle's low word, X = its high word, carry = set for an error
;; Entry:
;;   WithAttributes = X has the attributes
;; In: A = the size
.proc NewBlock
    ldx #ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL

    ;; Takes the attributes in X.
    WithAttributes:
    pha
    pha
    pea 0
    pha
    pea LOCATOR_OWNER + 1
    phx
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    bcs Failed
    pla
    plx
    rts

    ;; A has the error.
    Failed:
    plx
    plx
    rts
.endproc
