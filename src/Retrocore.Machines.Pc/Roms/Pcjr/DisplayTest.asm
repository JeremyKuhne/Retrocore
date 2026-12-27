; retrocore: style=strict

;; The tests of the display: 4, 5 and 8 in the menu.

;; Interrupt $88: tests the display. '4' shows the modes, one after the other, '8' does it with those that need 128K,
;; and '5' tests the light pen.
;; In: AH = 0 or 1 to show the picture, '4', '5' or '8' for a test, or $FF for the characters and the memory's pages
;; Out: DX = the error, two characters, or 0, BX = its code, carry = set, for a test
.proc TestDisplayModes
    xor bx, bx
    push bx
    or ah, ah
    je ShowPicture
    cmp ah, 1
    je ShowPicture
    cmp ah, '4'
    jne CheckAllModes
    jmp Modes
    CheckAllModes:
    cmp ah, '8'
    jne CheckPen
    in al, BoardStatus                  ; the memory expansion is absent when bit 3 is 1
    test al, 8
    pop bx
    je With128
    mov dx, $4100
    mov bx, dx
    stc
    retf 2
    With128:
    mov bl, $5A
    push bx
    jmps Modes
    CheckPen:
    cmp ah, '5'
    je Pen
    cmp ah, $FF
    je All
    pop bx
    iret
    ShowPicture:
    pop bx
    mov al, 5
    mov bp, DisplayPicture-ROM_BASE
    int $81
    int $82
    in al, BoardStatus
    test al, 8
    je Return
    mov bp, NoExpansionText-ROM_BASE
    int $82
    Return:
    iret
    All:
    call ShowCharacters
    mov cx, 6
    NextWait:
    push cx
    xor cx, cx
    Wait:
    loop Wait
    pop cx
    loop NextWait
    jmp TestPages

    ; The light pen paints the character that it is at, in a color that goes by the column. In the upper left corner it
    ; begins again.
    Pen:
    mov al, 1
    call SetTestMode
    mov bp, PenBackground-ROM_BASE
    call ShowRows
    mov bp, PenCorner-ROM_BASE
    xor dx, dx
    mov cx, 3
    NextBar:
    int $82
    loop NextBar
    NextPen:
    call StopAsked
    jae AskPen
    jmp DisplayTestPassed
    AskPen:
    mov ah, 4
    int $10
    or ah, ah
    je NextPen
    cmp dh, 2
    jg Mark
    cmp dl, 2
    jle Pen
    Mark:
    mov ah, 2
    mov bh, 0
    int $10
    mov al, 32
    and bl, $70
    cmp bl, $70
    jne WriteMark
    mov bl, 0
    WriteMark:
    call WriteAndMove
    jmps NextPen

    ; Text of 40 columns, with the 16 colors and their letters.
    Modes:
    mov al, 1
    call SetTestMode
    call ColorBorderGray
    mov bp, TextBackground-ROM_BASE
    call ShowRows
    push cs
    pop ds
    mov si, TelevisionColors-ROM_BASE
    mov dx, $0204
    mov cx, 5
    mov bp, DisplayPicture-ROM_BASE
    NextTelevision:
    int $82
    lodsb
    mov bl, al
    or dh, $80
    sub dl, 2
    loop NextTelevision
    mov bp, TelevisionNumbersText-ROM_BASE
    mov dx, $0A00
    int $82
    mov bl, 0
    mov bp, ColorRowText-ROM_BASE
    mov cx, 16
    NextColor:
    or dh, $80
    mov al, 65
    add al, bl
    mov ah, 14
    int $10
    int $82
    inc bl
    loop NextColor
    call WaitForTester
    jb Text40

    ; All of the characters.
    xor ax, ax
    call SetTestMode
    call ShowCharacters
    call WaitForTester
    Text40:
    jb Mode8

    ; Text of 40 columns, black on gray.
    mov bh, 0
    call ColorBorder
    mov al, 70
    mov bp, Text40Heading-ROM_BASE
    mov dx, $8103
    mov cx, 39
    call ShowColumns
    call WaitForTester
    Mode8:
    jb Modes5And4

    ; 160 by 200 dots with 16 colors.
    mov al, 8
    call SetTestMode
    mov ax, Block8-ROM_BASE
    mov bx, $0800
    mov cx, 8
    mov dx, $0201
    mov di, $FE01
    mov si, $F101
    mov bp, Mode8Heading-ROM_BASE
    call ShowGraphicsColors
    call WaitForTester
    Modes5And4:
    jb Check128

    ; 320 by 200 dots with 4 colors, first mode 5 and then mode 4.
    mov al, 5
    mov bh, 7
    mov bp, Mode5Heading-ROM_BASE
    mov cx, 2
    NextOfTwo:
    push cx
    call SetTestMode
    call ColorBorder
    mov ax, WideBlock-ROM_BASE
    mov bx, $0B08
    mov cx, 2
    mov dx, $0303
    mov di, $F907
    mov si, $EF07
    call ShowGraphicsColors
    call WaitForTester
    mov al, 4
    mov bh, 3
    mov bp, Mode4Heading-ROM_BASE
    pop cx
    loop NextOfTwo
    Check128:
    jb Text80
    pop bx
    push bx
    cmp bl, $5A
    je Mode9
    jmp Pages

    ; 320 by 200 dots with 16 colors.
    Mode9:
    mov al, 9
    call SetTestMode
    mov bh, 9
    call ColorBorder
    mov ax, Block9-ROM_BASE
    mov bx, $0800
    mov cx, 8
    mov dx, $0306
    mov di, $FE02
    mov si, $F102
    mov bp, Mode9Heading-ROM_BASE
    call ShowGraphicsColors
    call WaitForTester
    Text80:
    jb Mode6

    ; Text of 80 columns, first black on gray in mode 2 and then with colors in mode 3.
    mov cx, 79
    mov al, 2
    NextText:
    call SetTestMode
    mov al, 110
    mov bp, Text80Heading-ROM_BASE
    mov dx, $8106
    call ShowColumns
    call WaitForTester
    Mode6:
    jb ModeA
    or ch, ch
    mov cx, 335
    mov al, 3
    je NextText

    ; 640 by 200 dots with 2 colors.
    mov al, 6
    call SetTestMode
    call ColorBorderGray
    mov dx, $0302
    mov bp, Mode6Heading-ROM_BASE
    int $82
    mov cx, 2
    mov dx, $0B08
    mov bp, GrayRow-ROM_BASE
    NextHalf:
    push cx
    mov cl, 9
    NextLine:
    int $82
    loop NextLine
    mov bp, WhiteRow-ROM_BASE
    mov dx, $0622
    pop cx
    loop NextHalf
    call WaitForTester
    ModeA:
    jb CheckPages

    ; 640 by 200 dots with 4 colors.
    mov al, 10
    call SetTestMode
    mov bh, 5
    call ColorBorder
    mov bp, ModeAHeading-ROM_BASE
    mov ax, BlockA-ROM_BASE
    mov bx, $0B00
    mov cx, 2
    mov dx, $0303
    mov di, $F910
    mov si, $EF10
    call ShowGraphicsColors
    call WaitForTester
    CheckPages:
    jb PageShown

    ; The eight pages of text with 40 columns, each full of its number.
    Pages:
    xor ax, ax
    call SetTestMode
    mov ax, COLOR_MEMORY
    mov bl, $30
    mov cx, 8
    NextPage:
    push cx
    mov es, ax
    xor di, di
    mov al, bl
    mov ah, 7
    mov cx, $03E8
    rep
    stosw
    mov ax, es
    add ax, $0080
    inc bx
    pop cx
    loop NextPage
    mov ax, $0500
    mov cx, 8
    NextShown:
    push ax
    int $10
    pop ax
    call WaitForTester
    PageShown:
    jae GoOn
    jmp DisplayTestStopped
    GoOn:
    inc ax
    loop NextShown

    ; The memory's pages of 16K. The last 2K of each are kept first, in the last page.
    TestPages:
    xor ax, ax
    call SetTestMode
    mov ax, $0507
    int $10
    mov ax, $0580
    int $10
    push bx
    mov cx, COLOR_MEMORY
    mov es, cx
    sub cx, cx
    cld
    mov ds, cx
    mov di, cx
    mov si, $3800
    mov dx, si
    inc bl
    NextSave:
    mov ch, 4
    rep
    movsw
    dec bl
    add si, dx
    cmp si, dx
    jne NextSave
    or bl, bl
    je FillPages
    mov ch, $10
    mov ds, cx
    jmps NextSave

    ; Each page gets blocks of a color of its own.
    FillPages:
    mov cl, bh
    inc cl
    NextFill:
    push cx
    mov di, dx
    mov ax, $0581
    int $10
    mov ah, bl
    mov al, $DB
    inc bl
    mov cx, $0400
    rep
    stosw
    pop cx
    loop NextFill

    ; Each of them shows in turn, and <ReadShownColor> has to find its color.
    xor bh, bh
    mov cl, bl
    NextCheck:
    push cx
    mov ax, $0582
    int $10
    call ReadShownColor
    cmp ah, bh
    pop cx
    je PageGood
    mov bp, $FFFF
    mov dh, bh
    jmps Restore
    PageGood:
    inc bh
    loop NextCheck
    mov bp, 0

    ; What was in the pages goes back.
    Restore:
    mov ch, $B8
    mov ds, cx
    sub cx, cx
    cld
    mov es, cx
    mov si, cx
    mov di, $3800
    pop bx
    push bx
    mov cl, bh
    NextRestore:
    push cx
    mov cx, $0400
    rep
    movsw
    add di, dx
    cmp di, dx
    jne RestoreMore
    mov ch, $10
    mov es, cx
    RestoreMore:
    pop cx
    loop NextRestore
    pop bx
    mov ax, $0583
    int $10
    or bp, bp
    jne PageError
    jmps DisplayTestPassed
    nop
    PageError:
    mov bl, dh
    mov dx, $4200
    mov bh, dh
    pop ax
    stc
    retf 2
.endproc

;; Finds the color that the display shows.
;; Out: AH = the color, in bits 0 to 2: blue, green and red
;; Keeps: BX, DX, SI, DI, BP, DS, ES
.proc ReadShownColor
    push dx
    mov dx, DisplayControl
    xor ax, ax
    mov cx, 2

    ; The number that the gate array gets chooses the color whose dots bit 4 of its status shows.
    NextLine:
    push cx
    mov al, cl
    sub cx, cx
    out dx, al
    Look:
    in al, dx
    and al, $10
    jne IsOn
    loop Look
    Next:
    pop cx
    dec cl
    cmp cl, $FF
    jne NextLine
    pop dx
    ret
    IsOn:
    pop cx
    push cx
    inc cx
    xor al, al
    stc
    rcl al, cl
    or ah, al
    jmps Next
.endproc

;; The end of <TestDisplayModes> without an error.
.proc DisplayTestPassed
    xor dx, dx
    stc
    pop bx
    retf 2
.endproc

;; The end of <TestDisplayModes> after Fn and Break.
.proc DisplayTestStopped
    stc
    mov dx, $3F00
    pop bx
    mov bx, $FFFF
    retf 2
.endproc

;; Shows all of the characters, in text of 40 columns.
.proc ShowCharacters
    xor ax, ax
    call SetTestMode
    call ColorBorderGray
    mov dx, $0303
    mov bp, AsciiText-ROM_BASE
    int $82
    mov al, $FF
    mov bx, 15
    Next:
    inc al
    push ax
    call WriteAndMove
    mov al, 32
    call WriteAndMove
    cmp dl, 35
    jg EndOfRow
    pop ax
    jmps Next
    EndOfRow:
    cmp dh, 19
    je Done
    sub dl, 33
    inc dh
    mov ah, 2
    int $10
    pop ax
    jmps Next
    Done:
    pop ax
    ret
.endproc

;; Shows a text 25 times.
;; In: BP = the text
;; Out: DH = the row, DL = the column
.proc ShowRows
    xor dx, dx
    mov cx, 25
    Next:
    int $82
    loop Next
    ret
.endproc

;; Waits for a key.
;; Out: carry = set after Fn and Break
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc WaitForTester
    push ax
    push dx
    push bp
    push ds
    mov dx, $0080
    mov bp, WaitText-ROM_BASE
    int $82
    mov ax, BIOS_DATA
    mov ds, ax
    mov al, [BreakPressed]
    pop ds
    test al, $80
    clc
    je Return
    stc
    Return:
    pop bp
    pop dx
    pop ax
    ret
.endproc

;; Writes a character at the cursor, and moves on.
;; In: AL = the character, BL = its color, BH = the page
;; Out: DH = the row, DL = the column
;; Keeps: AX, BX, CX, SI, DI, BP, DS, ES
.proc WriteAndMove
    push ax
    push cx
    mov cx, 1
    mov ah, 9
    int $10
    mov ah, 3
    int $10
    inc dx
    mov ah, 2
    int $10
    pop cx
    pop ax
    ret
.endproc

;; Fills rows of the screen with characters.
;; In: AL = the last character of the first row, less 1, BP = the heading, CL = the last column, CH = 0 for one color,
;; else 1, DH = the heading's row, DL = its column
.proc ShowColumns
    mov bl, $70
    int $82
    mov bh, 0
    NextRow:
    or ch, ch
    je HaveColor
    mov ch, 1
    HaveColor:
    sub al, cl
    inc ah
    push ax
    inc dh
    mov dl, 0
    mov ah, 2
    int $10
    pop ax
    NextCharacter:
    inc ax
    or ch, ch
    je Write
    inc ch
    mov bl, ch
    Write:
    call WriteAndMove
    cmp dl, cl
    jle NextCharacter
    cmp dh, 24
    jl NextRow
    ret
.endproc

;; Shows blocks of a graphics mode's colors.
;; In: BP = the heading, AX = the text of a block, BL = the first color, BH = the times that a block is written, CX =
;; the pairs of blocks, DX = the first place, DI = what to add to get to the next block of a pair, SI = what to add to
;; get to the next pair
.proc ShowGraphicsColors
    int $82
    mov bp, ax
    NextPair:
    push cx
    mov cx, 2
    NextBlock:
    push cx
    xor cx, cx
    mov cl, bh
    NextRow:
    or dh, $80
    int $82
    loop NextRow
    add dx, di
    xchg di, si
    pop cx
    inc bx
    loop NextBlock
    pop cx
    loop NextPair
    ret
.endproc

;; Makes the border light gray.
.proc ColorBorderGray
    mov bh, 7
    ; Falls into <ColorBorder>.
.endproc

;; Sets the border's color.
;; In: BH = the color
.proc ColorBorder
    mov ax, $1001
    int $10
    ret
.endproc

;; Sets a display mode, without a cursor.
;; In: AL = the mode
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc SetTestMode
    push cx
    mov ah, 0
    int $10
    mov ah, 1
    mov ch, $20
    int $10
    pop cx
    ret
.endproc

;; A television in the menu, for <ShowText>, with the digits of its tests.
DisplayPicture:
    .byte 44
    .byte 10, " \  /", 11, 251, "  \/ ", 11, 251, 201, 205, 205, 205, 187, 11, 251
    .byte 186, 219, 219, 219, 199, 11, 251, 186, 219, 219, 219, 199, 11, 251
    .byte 200, 205, 205, 205, 188, 10, 12
    .byte 255
    .byte 11
    .byte 135, '4', 7, ',', 135, '8', 7, ',', 135, '5'
    .byte 116, 162, 162, 162, 162, 162, 253, 31, 125, 252

;; What follows it without the memory expansion: a plain 8 over the blinking one.
NoExpansionText:
    .byte 2
    .byte '8'
    .byte 114, 253, 47, 1, 253, 31, 127, 252

;; The colors of the first screen's second to fifth televisions: bright, blinking, black and reversed.
TelevisionColors:
    .byte $0F, $87, $00, $70

;; The numbers below the five televisions.
TelevisionNumbersText:
    .byte 12
    .byte " 1 2 3 4 5 "
    .byte 6, 1, 6, 1, 6, 1, 6, 1, 6, 1, 5, 253, 47, 85, 252

;; A bar of a color, two columns by five rows, around its letter in the middle row.
ColorRowText:
    .byte 2
    .byte 219
    .byte 121, 2, 119, 2, 253, 35, 119, 2, 119, 2, 120, 1, 252

;; The heading of the characters.
AsciiText:
    .byte 10
    .byte "ASCII ", 11, 10, 10
    .byte 255

;; Nothing to show, but a wait for a key.
WaitText:
    .byte 1
    .byte 252

;; The heading of the text with 80 columns.
Text80Heading:
    .byte 10
    .byte " 80 X 25 "
    .byte 255

;; The heading of the text with 40 columns.
Text40Heading:
    .byte 10
    .byte " 40 X 25 "
    .byte 255

;; A row of a block, in the modes with 320 by 200 dots and 4 colors.
WideBlock:
    .byte 2
    .byte 219
    .byte 11, 110, 252

;; The headings of the graphics modes, with the rows to go down below them.
Mode4Heading:
    .byte 21
    .byte "320 X 200 X 4 C", 11, 238, 10, 10, 10
    .byte 255

;; The one for mode 5.
Mode5Heading:
    .byte 21
    .byte "320 X 200 X 4 B", 11, 238, 10, 10, 10
    .byte 255

;; A block of mode 9.
Block9:
    .byte 2
    .byte 219
    .byte 5, 116, 252

;; The one for mode 9.
Mode9Heading:
    .byte 22
    .byte "320 X 200 X 16", 11, 239, 10, 10, 10, 10, 10
    .byte 255

;; The one for mode 6.
Mode6Heading:
    .byte 16
    .byte " 640 X 200 X 2 "
    .byte 255

;; A row of dots for mode 6.
GrayRow:
    .byte 2
    .byte 176
    .byte 36, 85, 252

;; A row of white for mode 6.
WhiteRow:
    .byte 2
    .byte 219
    .byte 36, 85, 252

;; A block of mode $0A.
BlockA:
    .byte 2
    .byte 219
    .byte 20, 101, 252

;; The one for mode $0A.
ModeAHeading:
    .byte 19
    .byte "640 X 200 X 4", 11, 240, 10, 10, 10
    .byte 255

;; A block of mode 8.
Block8:
    .byte 2
    .byte 219
    .byte 3, 118, 252

;; The one for mode 8.
Mode8Heading:
    .byte 24
    .byte "160 X 200 X 16", 11, 242, 10, 10, 10, 10, 10, 10, 10
    .byte 255

;; A row of the light pen's screen.
PenBackground:
    .byte 2
    .byte 219
    .byte 40, 81, 252

;; The corner where the light pen begins again.
PenCorner:
    .byte 3
    .byte 14, 219
    .byte 164, 118, 252

;; A row of lines for the text's first screen.
TextBackground:
    .byte 2
    .byte 196
    .byte 40, 81, 252
