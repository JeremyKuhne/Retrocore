; retrocore: style=strict
;; The fast font of ROM 03 ($134C-$155E): a version of the ROM's font in a file of the system disk, which draws plain
;; black text on white faster.

;; Finds the fast font in memory from the last time, or loads it from <FastFontPath>. Then the Message Center has its
;; handle for the next time. Far: a jsl calls it.
;; In: A = QuickDraw II's direct page
;; Out: the font's handle in the caller's long on the stack, with bit 31 set, carry = set when there is no font
.proc LoadFastFont
    ;; The font's address, or in <FindFastFont> the handle of the message.
    Font = $01

    ;; The address of the message about the font, and then in <FindFastFont> the font's handle.
    Message = $05

    ;; Its handle.
    MessageHandle = $09

    ;; The number of the open file.
    File = $0D

    ;; The font's bytes. In <FindFastFont> this and the word before aren't in use.
    Size = $0F

    ;; The caller's long.
    Result = $18

    pha
    phd
    tcd
    ldx #QUICKDRAW_PAGE_2
    stz <FastFontHandle,x
    stz <FastFontHandle + 2,x
    tsc
    sec
    sbc #16
    tcd
    tcs
    stz Result
    stz Result + 2
    jsr FindFastFont
    bcs OpenFile
    sta Result
    txa
    ora #$8000
    sta Result + 2
    ldx #0
    brl Finish

    ;; It isn't in memory. The parameters of each call are on the stack: opens the file.
    OpenFile:
    lda #0
    pha
    pha
    pea FIRMWARE_BANK >> 16
    pea FastFontPath
    pha
    tsc
    pea 0
    inc a
    pha
    pea SYSTEM_OPEN
    jsl SystemStackEntry
    tax
    pla
    ply
    ply
    ply
    ply
    bcc Opened
    brl Finish

    ;; Asks for the file's size.
    Opened:
    sta File
    pha
    pha
    pei (File)
    tsc
    pea 0
    inc a
    pha
    pea SYSTEM_GET_EOF
    jsl SystemStackEntry
    pla
    pla
    plx
    sta Size
    bcs CloseFile
    ldx #ATTRIBUTE_LOCKED | ATTRIBUTE_NO_SPECIAL
    jsr NewFastHandle
    bcc ReadFile
    brl CloseFile

    ;; There is a block for it: reads the file.
    ReadFile:
    sta Font
    sta Result
    txa
    ora #$8000
    sta Font + 2
    sta Result + 2
    ldy #2
    lda [Font],y
    tax
    lda [Font]
    sta Font
    stx Font + 2
    lda #0
    pha
    pha
    pha
    pei (Size)
    pei (Font + 2)
    pei (Font)
    pei (File)
    tsc
    pea 0
    inc a
    pha
    pea SYSTEM_READ
    jsl SystemStackEntry
    plx
    plx
    plx
    plx
    plx
    plx
    plx

    ;; Closes the file, and keeps the font if there was no error.
    CloseFile:
    php
    pei (File)
    tsc
    pea 0
    inc a
    pha
    pea SYSTEM_CLOSE
    jsl SystemStackEntry
    pla
    plp
    ldx #$FFFF
    bcs CheckError
    ldy #FONT_IN_ROM
    lda #SystemFontPointer & $FFFF
    sta [Font],y
    lda #SystemFontPointer >> 16
    ldy #FONT_IN_ROM + 2
    sta [Font],y
    ldy #HandleAttributes
    lda [Result],y
    and #$FFFF - ATTRIBUTE_LOCKED
    sta [Result],y
    jsr KeepFastFont
    ldx #0

    ;; X has 0 or an error, which disposes of the font.
    CheckError:
    cpx #0
    beq Finish
    lda Result + 2
    and #$00FF
    tax
    lda Result
    jsr DropFastHandle

    ;; Takes the frame off the stack.
    Finish:
    tdc
    clc
    adc #16
    tcs
    pld
    pla
    txa
    cmp #1
    rtl
.endproc

;; Asks the Message Center for the font of the last time, and has it stay in memory if it is there still. Then it
;; takes away the block with the message.
;; Out: A = the low word of the font's handle, X = the high word, carry = set when there is none
.proc FindFastFont
    stz LoadFastFont::Font
    stz LoadFastFont::Font + 2
    lda #FAST_FONT_MESSAGE_SIZE
    ldx #ATTRIBUTE_LOCKED
    jsr NewFastHandle
    bcs None
    sta LoadFastFont::Font
    stx LoadFastFont::Font + 2
    pea MESSAGE_GET
    pea MESSAGE_FAST_FONT
    phx
    pha
    ldx #TOOL_MESSAGE_CENTER
    jsl ToolDispatcher
    bcc HaveMessage

    ;; There is no good font: disposes of the message.
    DropMessage:
    lda LoadFastFont::Font
    ldx LoadFastFont::Font + 2
    jsr DropFastHandle

    ;; There is none.
    None:
    sec
    rts

    ;; Is the message the right one, and is the handle still one?
    HaveMessage:
    ldy #2
    lda [LoadFastFont::Font]
    sta LoadFastFont::Message
    lda [LoadFastFont::Font],y
    sta LoadFastFont::Message + 2
    ldy #MESSAGE_DATA
    lda [LoadFastFont::Message],y
    cmp #FAST_FONT_SIGNATURE
    bne DropMessage
    ldy #MESSAGE_FONT + 2
    lda [LoadFastFont::Message],y
    and #$00FF
    tax
    dey
    dey
    lda [LoadFastFont::Message],y
    sta LoadFastFont::Message
    stx LoadFastFont::Message + 2
    pei (LoadFastFont::Message + 2)
    pei (LoadFastFont::Message)
    ldx #TOOL_CHECK_HANDLE
    jsl ToolDispatcher
    bcs DropMessage
    lda [LoadFastFont::Message]
    ldy #2
    ora [LoadFastFont::Message],y
    bne Found
    lda LoadFastFont::Message
    ldx LoadFastFont::Message + 2
    jsr DropFastHandle
    bra DropMessage

    ;; The font is there: it isn't to be purged any more.
    Found:
    pea 0
    lda LoadFastFont::Message + 2
    pha
    lda LoadFastFont::Message
    pha
    ldx #TOOL_SET_PURGE
    jsl ToolDispatcher
    lda LoadFastFont::Font
    ldx LoadFastFont::Font + 2
    jsr DropFastHandle
    lda LoadFastFont::Message
    ldx LoadFastFont::Message + 2

    ;; Returns.
    Return:
    clc
    rts
.endproc

;; Gives the Message Center a message with the font's handle.
.proc KeepFastFont
    stz LoadFastFont::MessageHandle
    stz LoadFastFont::MessageHandle + 2
    lda #FAST_FONT_MESSAGE_SIZE
    ldx #ATTRIBUTE_LOCKED
    jsr NewFastHandle
    bcs FindFastFont::Return
    sta LoadFastFont::MessageHandle
    stx LoadFastFont::MessageHandle + 2
    ldy #2
    lda [LoadFastFont::MessageHandle]
    sta LoadFastFont::Message
    lda [LoadFastFont::MessageHandle],y
    sta LoadFastFont::Message + 2
    ldy #MESSAGE_DATA
    lda #FAST_FONT_SIGNATURE
    sta [LoadFastFont::Message],y
    lda LoadFastFont::Result
    ldy #MESSAGE_FONT
    sta [LoadFastFont::Message],y
    iny
    iny
    lda LoadFastFont::Result + 2
    sta [LoadFastFont::Message],y
    pea MESSAGE_ADD
    pea MESSAGE_FAST_FONT
    pei (LoadFastFont::MessageHandle + 2)
    pei (LoadFastFont::MessageHandle)
    ldx #TOOL_MESSAGE_CENTER
    jsl ToolDispatcher
    lda LoadFastFont::MessageHandle
    ldx LoadFastFont::MessageHandle + 2
    jsr DropFastHandle
    clc
    rts
.endproc

;; The path of the font's file, with its length.
FastFontPath:
    .byte 23, "*/System/Fonts/FastFont"

;; Disposes of a handle.
;; In: A = its low word, X = its high word
.proc DropFastHandle
    phx
    pha
    ldx #TOOL_DISPOSE_HANDLE
    jsl ToolDispatcher
    rts
.endproc

;; Asks for a block of memory.
;; In: A = its size, X = its attributes
;; Out: A = the low word of its handle, X = the high word, carry = set for an error
.proc NewFastHandle
    pha
    pha
    pea 0
    pha
    pea FAST_FONT_OWNER
    phx
    pha
    pha
    ldx #TOOL_NEW_HANDLE
    jsl ToolDispatcher
    pla
    plx
    rts
.endproc
