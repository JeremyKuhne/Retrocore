; retrocore: style=strict
;; Routines that push pointers and handles for calls, load window pointers and call other routines, and the two fonts
;; of icons for frames.

;; Pushes the pointer to the Window Manager's port, under the return address.
.proc PushWindowPort
    lda #GLOBALS_PORT
    bra PushPicture::PushPlace
.endproc

;; Pushes a pointer that nothing needs, under the return address. Nothing calls this.
.proc PushUnusedPlace
    lda #GLOBALS_UNUSED_PLACE
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the parameters for <Apple2gsToolbox:PaintPixels>, under the return address.
.proc PushPaintParameters
    lda #GLOBALS_PAINT_SOURCE
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the rectangle that a window moves to, under the return address.
.proc PushMovedTo
    lda #GLOBALS_MOVED_TO
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the one that it moves from, under the return address.
.proc PushMovedFrom
    lda #GLOBALS_MOVED_FROM
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the limits for dragging, under the return address.
.proc PushLimit
    lda #GLOBALS_LIMIT
    bra PushPicture::PushPlace
.endproc

;; Pushes a pointer that nothing needs, under the return address. Nothing calls this.
.proc PushUnusedBox
    lda #GLOBALS_UNUSED_BOX
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the rectangle that the mouse may leave the limits into, under the return address.
.proc PushSlop
    lda #GLOBALS_SLOP
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the place $9E in the tool set's block, under the return address: the bounds of the Window
;; Manager's port. As they start at the screen's first place, they have the screen's size.
.proc PushClipBox
    lda #GLOBALS_PORT_BOUNDS
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the screen's rectangle, under the return address.
.proc PushScreenBox
    lda #GLOBALS_SCREEN_BOX
    bra PushPicture::PushPlace
.endproc

;; Pushes the handle of the ROM's font of icons, under the return address: the place of the pointer to it.
.proc PushIconFont
    lda #GLOBALS_ICON_FONT
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the parameters for <WINDOW_MESSAGE_CALL>, under the return address.
.proc PushCall
    lda #GLOBALS_CALL_CODE
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the record for the screen's pixels, under the return address.
.proc PushScreen
    lda #GLOBALS_SCREEN
    bra PushPicture::PushPlace
.endproc

;; Pushes the pointer to the one for the desktop's picture, under the return address.
.proc PushPicture
    lda #$0072

    ;; Pushes the pointer to the place A in the tool set's block. Other routines go on here.
    PushPlace:
    ply
    pei (GlobalPointer + 2)
    clc
    adc GlobalPointer
    pha
    phy
    rts
.endproc

;; Pushes the pointer to <MouseLine>, under the return address.
.proc PushMousePlace
    lda #MouseLine
    bra PushOtherBox::Push
.endproc

;; Pushes the pointer to <Work>, under the return address.
.proc PushWork
    lda #Work
    bra PushOtherBox::Push
.endproc

;; Pushes the pointer to <BoxTop>, under the return address.
.proc PushBox
    lda #BoxTop
    bra PushOtherBox::Push
.endproc

;; Pushes the pointer to <MessageArgument>, under the return address.
.proc PushMessageArgument
    lda #MessageArgument
    bra PushOtherBox::Push
.endproc

;; Pushes the pointer to <OtherTop>, under the return address.
.proc PushOtherBox
    lda #OtherTop

    ;; Pushes the pointer to the place A in the direct page. Other routines go on here.
    Push:
    brl PushVariable & $FFFF
.endproc

;; Pushes the handle in <WorkRegion>, under the return address.
.proc PushWorkRegion
    ply
    pei (WorkRegion + 2)
    pei (WorkRegion)
    phy
    rts
.endproc

;; Pushes the handle in <DesktopRegion>, under the return address.
.proc PushDesktopRegion
    ply
    pei (DesktopRegion + 2)
    pei (DesktopRegion)
    phy
    rts
.endproc

;; Pushes the handle in <OtherRegion>, under the return address.
.proc PushOtherRegion
    ldx #OtherRegion
.endproc

;; Pushes a long word of the direct page, under the return address.
;; In: X = its place
.proc PushPageLong
    ply
    lda 2,x
    pha
    lda 0,x
    pha
    phy
    rts
.endproc

;; Pushes the handle of the clipping region of the Window Manager's port, under the return address.
.proc PushClip
    ldy #GLOBALS_CLIP + 2
    bra PushVisible::PushLong
.endproc

;; Pushes the handle of the visible region of that port, under the return address. Nothing calls this.
.proc PushVisible
    ldy #GLOBALS_VISIBLE + 2

    ;; Pushes the long word of the tool set's block whose high word is at Y.
    PushLong:
    plx
    lda [GlobalPointer],y
    pha
    dey
    dey
    lda [GlobalPointer],y
    pha
    phx
    rts
.endproc

;; Makes a new region, whose handle is in <WorkRegion>. The one before goes to <OtherRegion>.
.proc NewWorkRegion
    lda WorkRegion
    sta OtherRegion
    lda WorkRegion + 2
    sta OtherRegion + 2
    pha
    pha
    ldx #TOOL_NEW_RGN
    jsl ToolDispatcher
    pla
    sta WorkRegion
    plx
    stx WorkRegion + 2
    rts
.endproc

;; Makes a fixed block for the program.
;; In: A = the size
;; Out: A = the low word of the handle, X = its high word, carry = set for an error
.proc NewWindowBlock
    ldy ToolUser
    brl NewFixedBlock & $FFFF
.endproc

;; Begins a call whose last parameter is the pointer to a window: makes the system busy, keeps the direct page on the
;; stack and loads the pointer to the window's record. <Subject> gets the long word before it, which not all of the
;; calls have.
;; In: A = the tool set's direct page
.proc BeginWindowCall
    ;; The pointer to the window: its low word.
    WindowLow = $0B

    ;; Its high word.
    WindowHigh = $0D

    ;; The parameter before it: its low word.
    BeforeLow = $0F

    ;; Its high word.
    BeforeHigh = $11

    jsl IncrementBusyVector
    plx
    phd
    phx
    tcd
    lda BeforeLow,s
    sta Subject
    lda BeforeHigh,s
    sta Subject + 2

    ;; Loads the pointer only.
    LoadParameter:
    lda WindowHigh,s
    tax
    lda WindowLow,s
    brl LoadRecord

    ;; Has the pointer to a window in A and X be one to its record.
    LoadRecord:
    tay
    bne HasWindow
    txy
    beq Store

    ;; It isn't 0.
    HasWindow:
    sec
    sbc #WINDOW_POINTER_PORT
    bcs Store
    dex

    ;; The pointer is right.
    Store:
    sta WindowPointer
    stx WindowPointer + 2
    rts
.endproc

;; WindBootInit: does nothing. Some functions that the tool set doesn't have come here too.
;; Out: A = 0, carry = clear
.proc WindBootInit
    lda #0
    clc
    rtl
.endproc

;; Pushes a long word of the window's record, under the return address.
;; In: Y = the place of its high word
.proc PushWindowLong
    plx
    lda [WindowPointer],y
    pha
    dey
    dey
    lda [WindowPointer],y
    pha
    phx
    rts
.endproc

;; Out: A = the low word of a program's pointer to the window, X = its high word
.proc LoadWindowPointer
    ldx WindowPointer + 2
    lda WindowPointer
.endproc

;; Changes a pointer to a window's record to the one that programs have.
;; In: A = its low word, X = its high word
;; Out: A = the low word of the pointer, X = its high word, or 0 for 0
.proc ToWindowPointer
    bne IsWindow
    txy
    beq Exit

    ;; It isn't 0.
    IsWindow:
    clc
    adc #WINDOW_POINTER_PORT
    bcc Exit
    inx

    ;; Returns.
    Exit:
    rts
.endproc

;; Loads the rectangle around the desktop's region to <BoxTop>.
.proc LoadDesktopBox
    ldx DesktopRegion
    lda DesktopRegion + 1
    bra LoadRegionBox::Load
.endproc

;; Loads the rectangle around all of the window to <BoxTop>.
.proc LoadWindowBox
    ldy #WINDOW_STRUCTURE
.endproc

;; Loads the rectangle around a region of the window to <BoxTop>.
;; In: Y = the place of its handle
.proc LoadRegionBox
    ;; The region's handle, and then the pointer to its rectangle.
    RegionPointer = $DE

    lda [WindowPointer],y
    tax
    iny
    lda [WindowPointer],y

    ;; X has the two low bytes of the handle, and A the two in its middle.
    Load:
    stx RegionPointer
    sta RegionPointer + 1
    ldy #2
    lda [RegionPointer],y
    tay
    lda [RegionPointer]
    clc
    adc #REGION_BOX
    bcc HasPointer
    iny

    ;; The region's rectangle comes after its size.
    HasPointer:
    sta RegionPointer
    sty RegionPointer + 2
    ldy #6

    ;; The next word, from the end.
    CopyWord:
    tyx
    lda [RegionPointer],y
    sta BoxTop,x
    dey
    dey
    bpl CopyWord
    rts
.endproc

;; Is the window visible?
;; Out: zero = clear if it is, Y = <WINDOW_FRAME>
.proc IsWindowVisible
    ldy #WINDOW_FRAME
    lda [WindowPointer],y
    and #FRAME_VISIBLE
    rts
.endproc

;; Loads the rectangle around the window's content to <BoxTop>, with the content's height plus 1 in place of the
;; bottom, and the width plus 1 in place of the right side.
.proc LoadContentSize
    ldy #WINDOW_CONTENT
    jsr LoadRegionBox
    ldx #2

    ;; The next size.
    NextSide:
    lda BoxBottom,x
    sec
    sbc BoxTop,x
    inc a
    sta BoxBottom,x
    dex
    dex
    bpl NextSide
    rts
.endproc

;; Goes to a routine in any bank.
;; In: A = the two low bytes of the address, X = the two high ones
.proc CallRoutine
    dec a
    phx
    tsx
    inx
    txs
    pha
    rtl
.endproc

;; Has the port's origin be its first place.
.proc ResetOrigin
    lda #0
    tax

    ;; Has it be the place with the column in X and the line in A.
    SetTo:
    phx
    pha
    ldx #TOOL_SET_ORIGIN
    jsl ToolDispatcher
    rts
.endproc

;; The colors for windows without a color table: a black frame, a title in black on white, or white on black in the
;; active window, a white size box, and an information bar that is white and black.
StandardColors:
    .word $0000, $0F0F, $0000, $F0F0, $00F0

;; A rectangle.
UnusedRectangle:
    .word $0019, $001E, $00C7, $027F

;; The font of icons for a screen of 640 columns: the close box, a box while the mouse is in it, and the zoom box. As
;; QuickDraw II has its fonts, it is a header, the image of nine lines, and the tables of the places and of the
;; offsets and widths.
WideWindowIcons:
    .word $0006, $00CE, $0000, $000A, $0101, $01E6
    .word $9001, $0000, $0002, $0013, $0000, $FFF7, $000F
    .word $0009, $0025, $0000, $0009, $0000, $0003
    .byte $00, $00, $00, $00, $00, $00
    .byte $FF, $FF, $FF, $FF, $FF, $F8
    .byte $C0, $07, $9F, $CF, $06, $18
    .byte $C0, $07, $E7, $3F, $06, $18
    .byte $C0, $07, $B8, $EF, $FE, $18
    .byte $C0, $07, $E7, $3F, $00, $18
    .byte $C0, $07, $9F, $CF, $00, $18
    .byte $FF, $FF, $FF, $FF, $FF, $F8
    .byte $00, $00, $00, $00, $00, $00
    .word $0000, $000F, $001E, $002D, $002D
    .word $0213, $0213, $0213, $0401, $0000

;; The font of icons for a screen of 320 columns: the close box, a box while the mouse is in it, and the zoom box. As
;; QuickDraw II has its fonts, it is a header, the image of nine lines, and the tables of the places and of the
;; offsets and widths.
NarrowWindowIcons:
    .word $0006, $00CF, $0000, $000A, $0101, $01F2
    .word $9001, $0000, $0002, $000D, $0000, $FFF7, $0009
    .word $0009, $001C, $0000, $0009, $0000, $0002
    .byte $00, $00, $00, $00
    .byte $FF, $FF, $FF, $E0
    .byte $80, $DF, $62, $20
    .byte $80, $FB, $E2, $20
    .byte $80, $F5, $FE, $20
    .byte $80, $FB, $E0, $20
    .byte $80, $DF, $60, $20
    .byte $FF, $FF, $FF, $E0
    .byte $00, $00, $00, $00
    .word $0000, $0009, $0012, $001B, $001B
    .word $020D, $020D, $020D, $0401, $0000
