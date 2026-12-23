; retrocore: style=strict
;; The resources in the ROM and the calls that find them ($D301-$D8EF). The resources are the windows of
;; the Font Manager's dialog with their controls, and the table that translates keys.

;; The resources in the ROM: the type and the ID of each, and the address of its data. The place of that address
;; stands for a handle. A 0 for both ends them.
RomResources:

    ; A resource that has its own address.
    .word $FFFF
    .dword 1
SelfAddress:
    .dword FIRMWARE_BANK + SelfAddress

    ; The windows of the Font Manager.
    .word WINDOW_TEMPLATE_TYPE
    .dword FONT_WINDOW_320, FIRMWARE_BANK + FontWindow320
    .word WINDOW_TEMPLATE_TYPE
    .dword FONT_WINDOW_640, FIRMWARE_BANK + FontWindow640

    ; The standard keystroke translation table.
    .word KEY_TABLE_TYPE
    .dword KEY_TABLE_ID_HIGH << 16 | KEY_TABLE_ID | KEY_TABLE_STANDARD, FIRMWARE_BANK + StandardKeyTable
    .word 0
    .dword 0, 0

;; The window of the Font Manager's dialog with 320 pixels a line, as a template for <NewWindow2>.
FontWindow320:

    ; The size, and the bits of the frame.
    .word WINDOW_TEMPLATE_SIZE, $2021

    ; There is no title, zoomed size, color table, scrolling, information bar and routine of its own.
    .res 58, 0

    ; The rectangle, and the place in front of all windows.
    .word 25, 20, 185, 300
    .dword $FFFFFFFF

    ; The controls, and that these are the addresses of a list of templates.
    .dword FIRMWARE_BANK + FontWindow320Controls
    .word 3

;; The controls of <FontWindow320>.
FontWindow320Controls:
    .dword FIRMWARE_BANK + FontList, FIRMWARE_BANK + SizeList, FIRMWARE_BANK + SizeLine
    .dword FIRMWARE_BANK + OkButton320, FIRMWARE_BANK + CancelButton320, FIRMWARE_BANK + PlainBox
    .dword FIRMWARE_BANK + BoldBox, FIRMWARE_BANK + ItalicBox, FIRMWARE_BANK + UnderlineBox
    .dword FIRMWARE_BANK + OutlineBox, FIRMWARE_BANK + ShadowBox, FIRMWARE_BANK + FontTitle
    .dword FIRMWARE_BANK + SizeTitle, FIRMWARE_BANK + StyleTitle
    .dword 0

;; The window of the Font Manager's dialog with 640 pixels a line, as a template for <NewWindow2>.
FontWindow640:

    ; The size, and the bits of the frame.
    .word WINDOW_TEMPLATE_SIZE, $2021

    ; There is no title, zoomed size, color table, scrolling, information bar and routine of its own.
    .res 58, 0

    ; The rectangle, and the place in front of all windows.
    .word 25, 175, 185, 465
    .dword $FFFFFFFF

    ; The controls, and that these are the addresses of a list of templates.
    .dword FIRMWARE_BANK + FontWindow640Controls
    .word 3

;; The controls of <FontWindow640>.
FontWindow640Controls:
    .dword FIRMWARE_BANK + FontList, FIRMWARE_BANK + SizeList, FIRMWARE_BANK + SizeLine
    .dword FIRMWARE_BANK + OkButton640, FIRMWARE_BANK + CancelButton640, FIRMWARE_BANK + PlainBox
    .dword FIRMWARE_BANK + BoldBox, FIRMWARE_BANK + ItalicBox, FIRMWARE_BANK + UnderlineBox
    .dword FIRMWARE_BANK + OutlineBox, FIRMWARE_BANK + ShadowBox, FIRMWARE_BANK + FontTitle
    .dword FIRMWARE_BANK + SizeTitle, FIRMWARE_BANK + StyleTitle
    .dword 0

;; The list of the fonts. Each control's template has its count of fields, its ID, its rectangle, its kind, its flags,
;; more flags and a reference.
FontList:
    .word 8
    .dword 1
    .word 14, 15, 76, 250
    .dword CONTROL_LIST
    .word $0000, CONTROL_BY_POINTER
    .dword 1

    ; The members, those that show, the kind, the first one, the routine, and the height and the size of a member.
    .word 0, 0, 6, 1
    .dword 0
    .word 10, 8
    .dword 0, 0

;; The list of the sizes.
SizeList:
    .word 14
    .dword 2
    .word 90, 130, 152, 173
    .dword CONTROL_LIST
    .word $0000, CONTROL_BY_POINTER
    .dword 2

    ; The members, those that show, the kind, the first one, the routine, and the height and the size of a member.
    .word 0, 0, 2, 1
    .dword 0
    .word 10, 5
    .dword 0, 0

;; The line for a size.
SizeLine:
    .word 8
    .dword 3
    .word 101, 211, 112, 247
    .dword CONTROL_LINE
    .word $0000, CONTROL_BY_POINTER
    .dword 3

    ; The longest text, and no text to start with.
    .word 3
    .dword 0

;; The button for OK, with 640 pixels a line.
OkButton640:
    .word 7
    .dword 4
    .word 140, 205, 153, 275
    .dword CONTROL_BUTTON
    .word $0001, CONTROL_BY_POINTER
    .dword 4
    .dword FIRMWARE_BANK + OkText

;; The button for Cancel, with 640 pixels a line.
CancelButton640:
    .word 7
    .dword 5
    .word 122, 205, 135, 275
    .dword CONTROL_BUTTON
    .word $0000, CONTROL_BY_POINTER
    .dword 5
    .dword FIRMWARE_BANK + CancelText

;; The button for OK, with 320 pixels a line.
OkButton320:
    .word 7
    .dword 4
    .word 140, 205, 153, 265
    .dword CONTROL_BUTTON
    .word $0001, CONTROL_BY_POINTER
    .dword 4
    .dword FIRMWARE_BANK + OkText

;; The button for Cancel, with 320 pixels a line.
CancelButton320:
    .word 7
    .dword 5
    .word 122, 205, 135, 265
    .dword CONTROL_BUTTON
    .word $0000, CONTROL_BY_POINTER
    .dword 5
    .dword FIRMWARE_BANK + CancelText

;; The box for the style plain.
PlainBox:
    .word 8
    .dword 6
    .word 90, 17, 100, 122
    .dword CONTROL_CHECK_BOX
    .word $0000, CONTROL_BY_POINTER
    .dword 6
    .dword FIRMWARE_BANK + PlainText
    .word 0

;; The box for the style bold.
BoldBox:
    .word 8
    .dword 7
    .word 101, 17, 111, 122
    .dword CONTROL_CHECK_BOX
    .word $0000, CONTROL_BY_POINTER
    .dword 7
    .dword FIRMWARE_BANK + BoldText
    .word 0

;; The box for the style italic.
ItalicBox:
    .word 8
    .dword 8
    .word 112, 17, 122, 122
    .dword CONTROL_CHECK_BOX
    .word $0000, CONTROL_BY_POINTER
    .dword 7
    .dword FIRMWARE_BANK + ItalicText
    .word 0

;; The box for the style underline.
UnderlineBox:
    .word 8
    .dword 9
    .word 123, 17, 133, 122
    .dword CONTROL_CHECK_BOX
    .word $0000, CONTROL_BY_POINTER
    .dword 7
    .dword FIRMWARE_BANK + UnderlineText
    .word 0

;; The box for the style outline.
OutlineBox:
    .word 8
    .dword 10
    .word 134, 17, 144, 122
    .dword CONTROL_CHECK_BOX
    .word $0000, CONTROL_BY_POINTER
    .dword 7
    .dword FIRMWARE_BANK + OutlineText
    .word 0

;; The box for the style shadow.
ShadowBox:
    .word 8
    .dword 11
    .word 145, 17, 155, 122
    .dword CONTROL_CHECK_BOX
    .word $0000, CONTROL_BY_POINTER
    .dword 7
    .dword FIRMWARE_BANK + ShadowText
    .word 0

;; The title of the fonts.
FontTitle:
    .word 8
    .dword 12
    .word 4, 15, 14, 122
    .dword CONTROL_TEXT
    .word $FF01, CONTROL_BY_POINTER
    .dword 0

    ; The text, and its length.
    .dword FIRMWARE_BANK + FontText + 1
    .word 5

;; The title of the sizes.
SizeTitle:
    .word 8
    .dword 13
    .word 89, 205, 99, 280
    .dword CONTROL_TEXT
    .word $FF01, CONTROL_BY_POINTER
    .dword 0

    ; The text, and its length.
    .dword FIRMWARE_BANK + SizeText + 1
    .word 5

;; The title of the styles.
StyleTitle:
    .word 8
    .dword 14
    .word 78, 17, 88, 205
    .dword CONTROL_TEXT
    .word $FF01, CONTROL_BY_POINTER
    .dword 0

    ; The text, and its length.
    .dword FIRMWARE_BANK + StyleText + 1
    .word 6

;; A text of the dialog.
FontText:
    .byte 5, "Font:"

;; A text of the dialog.
StyleText:
    .byte 6, "Style:"

;; A text of the dialog.
SizeText:
    .byte 5, "Size:"

;; A text that no template here has.
OtherText:
    .byte 5, "Other"

;; Another one.
OtherSizeText:
    .byte 5, "Size:"

;; A text of the dialog.
OkText:
    .byte 2, "OK"

;; A text of the dialog.
CancelText:
    .byte 6, "Cancel"

;; A text of the dialog.
PlainText:
    .byte 5, "Plain"

;; A text of the dialog.
BoldText:
    .byte 4, "Bold"

;; A text of the dialog.
ItalicText:
    .byte 6, "Italic"

;; A text of the dialog.
UnderlineText:
    .byte 9, "Underline"

;; A text of the dialog.
OutlineText:
    .byte 7, "Outline"

;; A text of the dialog.
ShadowText:
    .byte 6, "Shadow"

;; The standard keystroke translation table: the character of each key, without Option and with it. The characters are
;; the Macintosh's.
StandardKeyTable:

    ; The keys without Option are their own characters.
    .repeat 128, key
    .byte key
    .endrepeat

    ; The control characters with Option.
    .repeat 32, key
    .byte key
    .endrepeat

    ; The other keys with Option.
    .byte $CA, $DA, $AE, $DC, $DD, $DE, $E0, $BE, $E1, $E2, $A1, $B1, $B2, $D0, $B3, $D6
    .byte $BC, $C1, $AA, $A3, $A2, $B0, $A4, $A6, $A5, $BB, $F2, $C9, $F8, $AD, $F9, $C0
    .byte $DB, $81, $F5, $82, $EB, $E4, $EC, $ED, $EE, $E9, $EF, $F0, $F1, $F7, $F6, $AF
    .byte $B8, $CE, $E5, $EA, $E6, $E8, $D7, $E3, $F4, $E7, $F3, $D2, $C7, $D4, $DF, $D1
    .byte $60, $8C, $BA, $8D, $B6, $AB, $C4, $A9, $FA, $5E, $C6, $FB, $C2, $B5, $7E, $BF
    .byte $B9, $CF, $A8, $A7, $A0, $AC, $C3, $B7, $C5, $B4, $BD, $D3, $C8, $D5, $D9, $7F

;; The dead keys of <StandardKeyTable>, and the place of each one's replacements in words from here.
StandardDeadKeys:
    .byte $60, (GraveCharacters - StandardDeadKeys) / 2
    .byte $5E, (CircumflexCharacters - StandardDeadKeys) / 2
    .byte $AB, (AcuteCharacters - StandardDeadKeys) / 2
    .byte $7E, (TildeCharacters - StandardDeadKeys) / 2
    .byte $AC, (DiaeresisCharacters - StandardDeadKeys) / 2
    .word 0

;; The characters after the grave accent: the next key, and the character of both.
GraveCharacters:
    .byte $61, $88, $41, $CB, $65, $8F, $69, $93, $6F, $98, $75, $9D, $20, $60
    .word 0

;; The characters after the circumflex: the next key, and the character of both.
CircumflexCharacters:
    .byte $61, $89, $65, $90, $69, $94, $6F, $99, $75, $9E, $20, $5E
    .word 0

;; The characters after the acute accent: the next key, and the character of both.
AcuteCharacters:
    .byte $45, $83, $61, $87, $65, $8E, $69, $92, $6F, $97, $75, $9C, $20, $AB
    .word 0

;; The characters after the tilde: the next key, and the character of both.
TildeCharacters:
    .byte $41, $CC, $4E, $84, $4F, $CD, $61, $8B, $6E, $96, $6F, $9B
    .word 0

;; The characters after the diaeresis: the next key, and the character of both.
DiaeresisCharacters:
    .byte $41, $80, $4F, $85, $55, $86, $61, $8A, $65, $91, $69, $95, $6F, $9A, $75, $9F, $79, $D8, $20, $AC
    .word 0

;; GetROMResource: loads a resource, or finds it in the ROM.
;; Out: A = 0 or the error, carry = set for an error
.proc GetROMResource
    ;; The caller's direct page.
    KeptPage = $01

    ;; The two return addresses.
    ReturnAddresses = $03

    ;; The resource's ID.
    Id = $09

    ;; The resource's type.
    Type = $0D

    ;; The handle, or the place of the ROM's address, for the caller.
    Result = $0F

    phd
    tsc
    tcd
    stz Result
    stz Result + 2
    pea 0
    ldx #TOOL_RESOURCE_STATUS
    jsl ToolDispatcher
    pla
    beq FindInRom
    pha
    pha
    lda Type
    pha
    lda Id + 2
    pha
    lda Id
    pha
    ldx #TOOL_LOAD_RESOURCE
    jsl ToolDispatcher
    pla
    plx
    bcs FindInRom
    sta Result
    stx Result + 2

    ; The Resource Manager has it.
    ldy #0
    brl Finish

    ;; Looks in <RomResources>.
    FindInRom:
    ldx #0

    ;; Is it this one?
    NextResource:
    lda l:FIRMWARE_BANK + RomResources,x
    cmp Type
    bne OtherResource
    lda l:FIRMWARE_BANK + RomResources + 2,x
    cmp Id
    bne OtherResource
    lda l:FIRMWARE_BANK + RomResources + 4,x
    cmp Id + 2
    bne OtherResource
    bra Found

    ;; A 0 ends them.
    OtherResource:
    lda l:FIRMWARE_BANK + RomResources,x
    ora l:FIRMWARE_BANK + RomResources + 2,x
    ora l:FIRMWARE_BANK + RomResources + 4,x
    beq NotFound
    txa
    clc
    adc #ROM_RESOURCE_SIZE
    tax
    bra NextResource

    ;; There is no such resource.
    NotFound:
    ldy #ERROR_NO_ROM_RESOURCE
    brl Finish

    ;; The caller gets the place of its address.
    Found:
    txa
    clc
    adc #RomResources + 6
    sta Result
    lda #0
    adc #FIRMWARE_BANK >> 16
    sta Result + 2
    ldy #0

    ;; Moves the return addresses over the parameters. Y has the error or 0.
    Finish:
    lda ReturnAddresses
    sta Id
    lda ReturnAddresses + 2
    sta Id + 2
    lda ReturnAddresses + 4
    sta Type
    pld
    plx
    plx
    plx
    tya
    cmp #1
    rtl
.endproc

;; ReleaseROMResource: gives a resource back to the Resource Manager. One of the ROM's needs nothing.
;; Out: A = 0, carry = clear
.proc ReleaseROMResource
    ;; The caller's direct page.
    KeptPage = $01

    ;; The two return addresses.
    ReturnAddresses = $03

    ;; The resource's ID.
    Id = $09

    ;; The resource's type.
    Type = $0D

    phd
    tsc
    tcd
    pea 0
    ldx #TOOL_RESOURCE_STATUS
    jsl ToolDispatcher
    pla
    beq IsRom
    pea 3
    lda Type
    pha
    lda Id + 2
    pha
    lda Id
    pha
    ldx #TOOL_RELEASE_RESOURCE
    jsl ToolDispatcher
    bcs IsRom
    ldy #0
    brl Finish

    ;; It is the ROM's, or the Resource Manager doesn't have it.
    IsRom:
    ldy #0

    ;; Moves the return addresses over the parameters.
    Finish:
    lda ReturnAddresses
    sta Id
    lda ReturnAddresses + 2
    sta Id + 2
    lda ReturnAddresses + 4
    sta Type
    pld
    plx
    plx
    plx
    tya
    cmp #1
    rtl
.endproc
