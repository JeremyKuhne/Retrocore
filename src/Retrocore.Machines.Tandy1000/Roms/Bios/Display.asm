; retrocore: style=strict

;; The display's services, interrupt $10.

;; Interrupt $10: the display's services. AH chooses one of <DisplayFunctions>, and another number does nothing. BX, CX
;; and DX are kept too, except by functions 3, 4, 15 and, for the memory's pages, 5, which give something back in them.
;; In: AH = the function
;; Keeps: SI, DI, BP, DS, ES
.proc DisplayServices
    call SaveRegisters
    cld
    mov di, $0022
    nop
    call CheckFunction
    jb BadDisplayFunction
    cs
    jmp word [di+DisplayFunctions-ROM_BASE]
.endproc

;; The seventeen functions of <DisplayServices>.
DisplayFunctions:
    .word SetMode-ROM_BASE, SetCursorShape-ROM_BASE, MoveCursor-ROM_BASE
    .word ReadCursor-ROM_BASE, ReadPen-ROM_BASE, ShowPage-ROM_BASE
    .word ScrollUp-ROM_BASE, ScrollDown-ROM_BASE, ReadCharacter-ROM_BASE
    .word WriteWithAttribute-ROM_BASE, WriteCharacter-ROM_BASE, SetColors-ROM_BASE
    .word WriteDot-ROM_BASE, ReadDot-ROM_BASE, WriteTerminal-ROM_BASE
    .word ReadMode-ROM_BASE, SetPalette-ROM_BASE

;; Ends <DisplayServices> for a function that it doesn't have.
.proc BadDisplayFunction
    jmp RestoreRegisters
.if VERSION = 2
    .res $FF0A4-*, $FF
.else
    .res $FF0A4-*
.endif
.endproc

;; The values of the 6845's registers 0 to 15 like <ModeTable>, for a television, which F12 at the start chooses, and in
;; version 2 also F2. A character has eight lines, but on the monochrome display.
TelevisionModeTable:
.if VERSION = 2
    ; 40 columns.
    .byte $38, $28, $2D, $08, $1F, $06, $19, $1C, $02, $07, $06, $07, $00, $00, $00, $00

    ; 80 columns.
    .byte $71, $50, $59, $10, $1F, $06, $19, $1C, $02, $07, $06, $07, $00, $00, $00, $00

    ; Graphics with two banks.
    .byte $38, $28, $2D, $08, $7F, $06, $64, $70, $02, $01, $06, $07, $00, $00, $00, $00

    ; The monochrome display.
    .byte $61, $50, $52, $0F, $19, $06, $19, $19, $02, $0D, $0B, $0C, $00, $00, $00, $00

    ; Graphics with four banks.
    .byte $71, $50, $59, $10, $3F, $06, $32, $38, $02, $03, $06, $07, $00, $00, $00, $00
.else
    .byte $38, $28, $2C, $08, $1F, $06, $19, $1C, $02, $07, $06, $07, $00, $00, $00, $00
    .byte $71, $50, $58, $10, $1F, $06, $19, $1C, $02, $07, $06, $07, $00, $00, $00, $00
    .byte $38, $28, $2C, $08, $7F, $06, $64, $70, $02, $01, $06, $07, $00, $00, $00, $00
    .byte $61, $50, $52, $0F, $19, $06, $19, $19, $02, $0D, $0B, $0C, $00, $00, $00, $00
    .byte $71, $50, $58, $10, $3F, $06, $32, $38, $02, $03, $06, $07, $00, $00, $00, $00
.endif

;; For each of the modes 0 to 10: the place of its registers in <ModeTable>, the value for <ColorMode>, the columns, and
;; the high byte of a page's length.
ModeTables:
    .byte $00, $2C, $28, $08
    .byte $00, $28, $28, $08
    .byte $10, $2D, $50, $10
    .byte $10, $29, $50, $10
    .byte $20, $2A, $28, $40
    .byte $20, $2E, $28, $40
    .byte $20, $1E, $50, $40
    .byte $30, $29, $50, $40
    .byte $20, $2A, $14, $40
    .byte $40, $2B, $28, $80
    .byte $40, $3B, $50, $80

;; Function 0 of <DisplayServices>: sets a mode, clears the display's memory, and shows page 0. In modes 0 to 3 there
;; are characters, in 4 and 5 320 dots of 4 colors, in 6 640 dots of 2, in 8 160 dots of 16, in 9 320 dots of 16, and in
;; 10 640 dots of 4. Mode 7 is a monochrome adapter's.
;; In: AL = the mode, with bit 7 set to leave the memory as it is
.proc SetMode
    ; With the monochrome display of <Equipment> it is always mode 7.
    push ax
    and al, $7F
    mov bx, [Equipment]
    and bl, $30
    cmp bl, $30
.if VERSION = 2
    jne HaveMode
    mov al, 7

    ; Mode 7 needs a monochrome adapter. The 1000 looks for none, so it never sets the mode.
    HaveMode:
    test byte [BoardFlags], MONOCHROME_CARD
    jne ForCard
.else
    jne CheckMode
    mov al, 7
.endif
    CheckMode:
    cmp al, 7
    je BadMode
.if VERSION = 2
    ; With a color adapter on the bus the modes above 7 are not there.
    ForCard:
    test byte [BoardFlags], COLOR_CARD
    je ForBoard
    cmp al, 7
    jbe GoodMode
    jmps BadMode
.endif
    ForBoard:
    cmp al, 10
    jbe GoodMode
    BadMode:
    pop ax
    jmp RestoreRegisters
    GoodMode:
    mov [DisplayMode], al
.if VERSION = 2
    ; The board's array begins with plain colors.
    test byte [BoardFlags], COLOR_CARD
    jne FindPort
    push ax
    mov dx, VideoArray
    mov al, ARRAY_MODE
    out dx, al
    mov al, 0
    add dx, 4
    out dx, al
    pop ax
.endif
    FindPort:
    xor ah, ah
    mov dx, COLOR_CRTC
    cmp al, 7
    jne FindTables
.if VERSION = 2
    ; Without an adapter, the array gives the monochrome adapter's ports. This never happens, as mode 7 was turned down
    ; above.
    test byte [BoardFlags], MONOCHROME_CARD+COLOR_CARD
    jne Monochrome
    push ax
    mov dx, VideoArray
    mov al, ARRAY_MODE
    out dx, al
    add dx, 4
    mov al, 3
    out dx, al
    pop ax
.endif

    ; The picture is off until the end. The monochrome adapter needs bit 0 or it stops the machine.
    Monochrome:
    mov ah, $21
    mov dx, MONOCHROME_CRTC
    FindTables:
    push ax
    push dx

    ; What <ModeTables> has for the mode: BL, its registers; CL, the value for <ColorMode>.
    xor ah, ah
    shl al, 1
    shl al, 1
    mov si, ax
    xor bx, bx
    cs
    mov bl, [si+ModeTables-ROM_BASE]
    cs
    mov cl, [si+ModeTables-ROM_BASE+1]
    xor ax, ax
    cs
    mov al, [si+ModeTables-ROM_BASE+2]
    mov [Columns], ax
    xor ax, ax
    cs
    mov ah, [si+ModeTables-ROM_BASE+3]
    mov [PageLength], ax
    pop dx
    pop ax
    mov [ModeRegister], cl
    mov [CrtcPort], dx

    ; The adapter's mode register.
    add dx, 4
    mov al, ah
    out dx, al
    xor ax, ax
    mov es, ax
    push dx
.if VERSION = 2
    ; Which part of the memory the display shows: the last 16K, or 32K in modes 9 and 10.
    test byte [BoardFlags], COLOR_CARD
    jne FindRegisters
    cmp byte [DisplayMode], 7
    jne SetPages
    test byte [BoardFlags], MONOCHROME_CARD
    je SetPages
    jmps FindRegisters
.endif
    SetPages:
    mov al, $3F
    cmp byte [DisplayMode], 9
    jb PutPages
    mov al, $F6
    PutPages:
    mov dx, PageRegister
    out dx, al
    mov [ShownPages], al
.if VERSION = 2
    ; With 256K of its own, bits 17 and 18 of the addresses choose the last part of it, which depends on where it
    ; begins.
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    mov al, 0
    je PutHighPages
    cmp word [TotalMemory], $0180
    je PutHighPages
    cmp word [TotalMemory], $0280
    je PutHighPages
    mov al, $28
    PutHighPages:
    mov dx, HighPageRegister
    out dx, al
    mov [HighPages], al
.endif

    ; The registers' values are where <ModeTableVector> says,
    FindRegisters:
    mov si, ModeTableVector
    es
    mov di, [si]
    add di, bx
    es
    mov ax, [si+2]
    mov es, ax
.if VERSION = 2
    ; but a color adapter gets its own ones for the BIOS's.
    test byte [BoardFlags], COLOR_CARD
    je HaveRegisters
    cmp ax, BIOS_SEGMENT
    jb HaveRegisters
    mov ax, cs
    mov es, ax
    mov di, CardModeTable-ROM_BASE
    add di, bx
.endif

    ; The 6845's first 16 registers.
    HaveRegisters:
    xor bh, bh
    xor cx, cx
    NextRegister:
    mov dx, [CrtcPort]
    mov al, cl
    out dx, al
    inc dx
    mov bl, cl
    es
    mov al, [bx+di]
    out dx, al
    inc cx
    cmp cx, 16
    jl NextRegister

    ; A cursor of two lines, page 0, and the colors after a reset.
    mov word [CursorShape], $0607
    mov word [PageStart], 0
    mov byte [DisplayPage], 0
    mov byte [ColorRegister], $30
    pop dx
    pop ax
    push dx
    test al, $80
    jne ResetCursors

    ; Blanks for text, or 0 for graphics. It is 16K, 32K in modes 9 and 10, or the monochrome adapter's 4K.
    mov ax, COLOR_MEMORY
    mov cx, $2000
    cmp byte [DisplayMode], 9
    jb ChooseBlank
    mov cx, $4000
    ChooseBlank:
    mov bx, $0720
    cmp byte [DisplayMode], 7
    jne MaybeGraphics
    mov ax, MONOCHROME_MEMORY
    mov cx, $0800
    jmps Clear
    MaybeGraphics:
    cmp byte [DisplayMode], 4
    jl Clear
    xor bx, bx
    Clear:
    mov es, ax
    xor di, di
    mov ax, bx
    rep
    stosw

    ; Each page's cursor goes to the top left.
    ResetCursors:
    mov ax, ds
    mov es, ax
    xor ax, ax
    lea di, [CursorPositions]
    mov cx, 8
    rep
    stosw
    cmp byte [DisplayMode], 7
.if VERSION = 2
    je SetUpArray
.else
    je SetUpVideoArray
.endif

    ; $30: a black background, and in modes 4 and 5 bright cyan, magenta and white. $3F for modes 6, 8 and 9, and 0 for
    ; mode 10.
    mov al, $30
    cmp byte [DisplayMode], 6
    jl PutColors
    mov al, $3F
    cmp byte [DisplayMode], 10
    jne PutColors
    mov al, 0
    PutColors:
    mov dx, ColorPort
    out dx, al
    mov [ColorRegister], al
.if VERSION = 2
    SetUpArray:
    test byte [BoardFlags], COLOR_CARD
    jne ShowPicture
    cmp byte [DisplayMode], 7
    je ShowPicture
    call SetUpVideoArray
    ShowPicture:
    pop dx
    mov al, [ModeRegister]
    out dx, al
    jmp RestoreRegisters
.endif
.endproc

.if VERSION = 1

;; Goes on from <SetMode>: sets the board's video array up for the mode, which is the palette, the border and the kind
;; of colors, shows the picture, and ends <DisplayServices>.
;; In: DisplayMode = the mode, on the stack the mode register's port
.proc SetUpVideoArray
    ; The board's video array: color 0 to 15 is itself.
    mov bl, PALETTE
    mov cx, 16
    mov dx, VideoArray
    xor ah, ah
    NextColor:
    mov al, bl
    out dx, al
    add dx, 4
    mov al, ah
    out dx, al
    inc bl
    inc ah
    sub dx, 4
    loop NextColor

    ; Mode 10 has four colors: 0, 3, 5 and 15.
    cmp byte [DisplayMode], 10
    jne SetArrayMode
    mov al, PALETTE+1
    out dx, al
    mov al, 3
    add dx, 4
    out dx, al
    sub dx, 4
    mov al, PALETTE+2
    out dx, al
    mov al, 5
    add dx, 4
    out dx, al
    sub dx, 4
    mov al, PALETTE+3
    out dx, al
    mov al, 15
    add dx, 4
    out dx, al
    sub dx, 4

    ; All bits of a color count, and the border is black.
    SetArrayMode:
    mov al, PALETTE_MASK
    out dx, al
    add dx, 4
    mov al, $0F
    out dx, al
    sub dx, 4
    mov al, BORDER_COLOR
    out dx, al
    add dx, 4
    xor al, al
    out dx, al
    sub dx, 4

    ; <ARRAY_MODE> is 0 in modes 0 to 6, 4 in mode 7, $14 in modes 8 and 9, and $0C in mode 10.
    mov al, ARRAY_MODE
    out dx, al
    add dx, 4
    mov al, 0
    cmp byte [DisplayMode], 6
    jle MaybeMode9
    mov al, 4
    cmp byte [DisplayMode], 8
    jne MaybeMode9
    mov al, $14
    jmps PutArrayMode
    nop
    MaybeMode9:
    cmp byte [DisplayMode], 9
    jne MaybeMode10
    mov al, $14
    jmps PutArrayMode
    nop
    MaybeMode10:
    cmp byte [DisplayMode], 10
    jne PutArrayMode
    mov al, $0C
    PutArrayMode:
    out dx, al

    ; F1 at the start: a palette of grays.
    cmp byte [GrayPalette], $FF
    jne Done
    mov ah, PALETTE
    mov si, GrayColors-ROM_BASE
    mov cx, 16
    nop
    mov dx, VideoArray
    NextGray:
    mov al, ah
    out dx, al
    add dx, 4
    cs
    mov al, [si]
    out dx, al
    sub dx, 4
    inc si
    inc ah
    loop NextGray

    ; The picture is right only with a register below $10 chosen.
    Done:
    mov dx, VideoArray
    xor al, al
    out dx, al
    ShowPicture:
    pop dx
    mov al, [ModeRegister]
    out dx, al
    jmp RestoreRegisters
.endproc
.endif

;; Function 1 of <DisplayServices>.
;; In: CH = the cursor's first line, CL = its last one
.proc SetCursorShape
    mov bh, 10
    mov bl, 11
    call WriteCrtc
    mov [CursorShape], cx
    jmp RestoreRegisters
.endproc

;; Function 2 of <DisplayServices>.
;; In: DH = the row, DL = the column, BH = the page
.proc MoveCursor
    call PlaceCursor
    jmp RestoreRegisters
.endproc

;; Moves a page's cursor.
;; In: DH = the row, DL = the column, BH = the page, which counts only in the text modes
;; Keeps: SI, BP
.proc PlaceCursor
    cmp byte [DisplayMode], 4
    jl HavePage
    xor bh, bh
    HavePage:
    lea di, [CursorPositions]
    push bx
    mov bl, bh
    xor bh, bh
    shl bx, 1
    mov [bx+di], dx
    pop bx
    cmp [DisplayPage], bh

    ; The 6845 has the cursor of the shown page.
    jne Return
    call ShowCursorAt
    Return:
    ret
.endproc

;; Gives the 6845 the cursor's place in the shown page.
;; In: DH = the row, DL = the column
;; Keeps: SI, DI, BP
.proc ShowCursorAt
    mov al, dh
    mul byte [Columns]
    xor dh, dh
    add ax, dx
    mov cx, ax
    mov ax, [PageStart]
    shr ax, 1
    add cx, ax

    ; Its registers 14 and 15 count characters from the start of the memory.
    mov bh, 14
    mov bl, 15
    jmp WriteCrtc
.endproc

;; Function 3 of <DisplayServices>.
;; In: BH = the page
;; Out: DH = the cursor's row, DL = its column, CX = <CursorShape>
.proc ReadCursor
    cmp byte [DisplayMode], 4
    jl HavePage
    xor bh, bh
    HavePage:
    mov bl, bh
    call GetCursorPlace
    mov bp, sp
    mov [bp+10], dx
    mov cx, [CursorShape]
    mov [bp+12], cx
    jmp RestoreRegisters
.endproc

;; Function 4 of <DisplayServices>.
;; Out: AH = 1 when the light pen has a place, DH = its row, DL = its column, CH = its line, BX = its dot; or AH = 0
.proc ReadPen
    mov dx, VideoArray

    ; Bit 1 of the status: the pen's trigger.
    in al, dx
    mov ah, 0
    test al, 2
    jne HavePlace
    jmp Return

    ; The 6845 keeps the place in its registers 16 and 17. It comes four characters late.
    HavePlace:
    mov dx, [CrtcPort]
    mov al, $10
    out dx, al
    inc dx
    in al, dx
    mov bh, al
    dec dx
    mov al, $11
    out dx, al
    inc dx
    in al, dx
    mov ah, bh
    sub ax, 4

    ; The pen's next place may come.
    mov dx, LightPenReset
    out dx, al
    mov bp, sp

    ; The characters: the row and the column, and the first dot of both.
    cmp byte [DisplayMode], 4
    jae Graphics
    xor dx, dx
    mov bx, [Columns]
    div bx
    mov dh, al
    mov [bp+10], dx
    mov cl, 3
    shl al, cl
    mov [bp+13], al
    xor bx, bx
    mov bl, dl
    shl bx, cl
    mov [bp+14], bx
    jmp Done

    ; Two banks: AX is the character's place. The second bank begins at $1000 characters.
    Graphics:
    xor dx, dx
    cmp byte [DisplayMode], 9
    jae FourBanks
    add ax, 2
    cmp ax, $1000
    jb HaveBank
    sub ax, $0FD8

    ; A line has 40 characters of the 6845.
    HaveBank:
    mov bx, 40
    div bx
    shl ax, 1
    mov [bp+13], al
    shl dx, 1
    shl dx, 1
    cmp byte [DisplayMode], 8
    je HaveDot
    shl dx, 1
    cmp byte [DisplayMode], 6
    jne HaveDot
    shl dx, 1
    HaveDot:
    mov [bp+14], dx
    jmps PutRow
.if VERSION = 1
    nop
.endif

    ; Four banks of $1000 characters, with 80 in a line. The bank is the line's lower two bits.
    FourBanks:
    mov bx, 80
    cmp ax, $3000
    jb Not3
    sub ax, $3000
    div bx
    shl ax, 1
    shl ax, 1
    add ax, 3
    jmps HaveLine
.if VERSION = 1
    nop
.endif
    Not3:
    cmp ax, $2000
    jb Not2
    sub ax, $2000
    div bx
    shl ax, 1
    shl ax, 1
    add ax, 2
    jmps HaveLine
.if VERSION = 1
    nop
.endif
    Not2:
    cmp ax, $1000
    jb Not1
    sub ax, $1000
    div bx
    shl ax, 1
    shl ax, 1
    add ax, 1
    jmps HaveLine
.if VERSION = 1
    nop
.endif
    Not1:
    div bx
    shl ax, 1
    shl ax, 1
    HaveLine:
    shl dx, 1
    shl dx, 1
    cmp byte [DisplayMode], 10
    jne PutDot
    shl dx, 1
    PutDot:
    mov [bp+13], al
    mov [bp+14], dx

    ; The row and the column from the line and the dot.
    PutRow:
    mov al, [bp+13]
    mov cl, 3
    shr al, cl
    mov dx, [bp+14]
    shr dx, cl
    mov dh, al
    mov [bp+10], dx
    Done:
    mov ah, 1
    Return:
    jmp RestoreRegisters
.endproc

;; Function 5 of <DisplayServices>: shows a page of a text mode, or for AL above $7F reads or changes which 16K of the
;; memory the display shows, and which one the processor sees.
;; In: AL = the page; or $80 to read the numbers, $81 to set the processor's, $82 to set the display's, $83 to set both,
;;     BL = the processor's 16K, BH = the display's
;; Out: BL = the processor's number now, BH = the display's, both only for AL from $80 to $83
;; A number above $83 does nothing. The carry for it is lost, as the flags of the caller come back.
.proc ShowPage
    test al, $80
.if VERSION = 2
    jne MemoryPages
.else
    jne CheckNumber
.endif
    cmp byte [DisplayMode], 4
    jl TextPage
    jmp RestoreRegisters

    ; Where the page starts, for the 6845 in characters.
    TextPage:
    mov [DisplayPage], al
    mov ax, [PageLength]
    xor bh, bh
    mov bl, [DisplayPage]
    mul bx
    mov [PageStart], ax
    mov cx, ax
    sar cx, 1
    mov bh, 12
    mov bl, 13
    call WriteCrtc
    mov bl, [DisplayPage]
    call GetCursorPlace
    call ShowCursorAt
    jmp RestoreRegisters
.if VERSION = 2
    ; A color adapter has no such pages.
    MemoryPages:
    test byte [BoardFlags], COLOR_CARD
    je HavePages
    FarBad:
    jmp Bad
    HavePages:
    mov bp, sp
.endif
    CheckNumber:
    mov ah, al
    cmp ah, $84
.if VERSION = 2
    jae FarBad
    cmp ah, $80
    jne NotRead
    jmps FarRead
.else
    jae Bad
    cmp ah, $80
    je Read
.endif

    ; Both numbers go to bits 0 to 5 of <PageRegister>.
    NotRead:
    and bl, 7
    and bh, 7
    mov cl, 3
    shl bl, cl
    mov al, [ShownPages]

    ; The processor's alone.
    cmp ah, $81
    jne NotProcessor
    and al, $C7
    or al, bl
.if VERSION = 2
    mov [ShownPages], al
    mov dx, PageRegister
    out dx, al

    ; With 256K, bit 3 of the number goes to <HighPageRegister>, turned over unless the display's
    ; 256K begin at $20000 or $60000.
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je FarRead
    mov bx, [bp+14]
    and bl, 8
    cmp word [TotalMemory], $0180
    je PutHighProcessor
    cmp word [TotalMemory], $0280
    je PutHighProcessor
    xor bl, 8
    PutHighProcessor:
    mov cl, 2
    shl bl, cl
    mov al, [HighPages]
    and al, $9F
    or al, bl
    mov [HighPages], al
    mov dx, HighPageRegister
    out dx, al
    FarRead:
    jmp Read
.else
    jmps PutBoth
    nop
.endif

    ; The display's alone.
    NotProcessor:
    cmp ah, $82
    jne Both
    and al, $F8
    or al, bh
.if VERSION = 2
    mov [ShownPages], al
    mov dx, PageRegister
    out dx, al

    ; With 256K, bit 3 of the number is changed, but the bits that go out are those of the other number, BL.
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je Read
    mov bx, [bp+14]
    and bh, 8
    cmp word [TotalMemory], $0180
    je PutHighDisplay
    cmp word [TotalMemory], $0280
    je PutHighDisplay
    xor bh, 8
    PutHighDisplay:
    mov al, [HighPages]
    and al, $E7
    or al, bl
    mov [HighPages], al
    mov dx, HighPageRegister
    out dx, al
    jmps Read
.else
    jmps PutBoth
    nop
.endif

    ; Both.
    Both:
    and al, $C0
    or al, bl
    or al, bh
    PutBoth:
    mov [ShownPages], al
    mov dx, PageRegister
    out dx, al
.if VERSION = 2

    ; With 256K, both have a bit 3.
    in al, BoardStatus
    test al, OWN_DISPLAY_MEMORY
    je Read
    mov bx, [bp+14]
    and bh, 8
    and bl, 8
    cmp word [TotalMemory], $0180
    je PutHighBoth
    cmp word [TotalMemory], $0280
    je PutHighBoth
    xor bx, $0808
    PutHighBoth:
    mov cl, 2
    shl bl, cl
    mov al, [HighPages]
    and al, $87
    or al, bl
    or al, bh
    mov [HighPages], al
    mov dx, HighPageRegister
    out dx, al
.endif

    ; The numbers now: the display's, and the processor's.
    Read:
    mov bp, sp
    mov al, [ShownPages]
    and al, 7
    mov bh, al
.if VERSION = 2
    mov al, [HighPages]
    and al, 8
    cmp word [TotalMemory], $0180
    je HaveDisplay
    cmp word [TotalMemory], $0280
    je HaveDisplay
    xor al, 8
    HaveDisplay:
    or bh, al
.endif
    mov al, [ShownPages]
    mov cl, 3
    shr al, cl
    and al, 7
    mov bl, al
.if VERSION = 2
    mov al, [HighPages]
    and al, $20
    mov cl, 2
    shr al, cl
    cmp word [TotalMemory], $0180
    je HaveProcessor
    cmp word [TotalMemory], $0280
    je HaveProcessor
    xor al, 8
    HaveProcessor:
    or bl, al
.endif
    mov [bp+14], bx
    clc
    jmp RestoreRegisters
    Bad:
    stc
    jmp RestoreRegisters
.endproc

;; Function 6 of <DisplayServices>.
;; In: AL = how many rows, or 0 to clear the window, CH = the window's first row, CL = its first column, DH = its last
;;     row, DL = its last column, BH = the color of the new rows
.proc ScrollUp
    push ax
    mov bp, sp
    mov word [bp+0], 0
    call ScrollWindow
    pop bx
    jmp RestoreRegisters
.endproc

;; Scrolls a window, or clears it.
;; In: AL = how many rows, or 0 to clear the window, CX = the window's first row and column, DX = its last ones, BP =
;;     where the direction is on the stack, 0 up or 1 down, before what <SaveRegisters> put there
.proc ScrollWindow
    ; AH: the columns of the window.
    mov ah, dl
    sub ah, cl
    inc ah
    cmp ah, 0
.if VERSION = 2
    ja HaveColumns
.else
    jg HaveColumns
.endif
    jmp Return

    ; As many rows as the window has, or more, clear it.
    HaveColumns:
    mov bl, dh
    sub bl, ch
    cmp al, bl
    jle HaveRows
    xor al, al
    HaveRows:
    call CheckGraphics
    jae Text
    jmp ScrollGraphics

    ; When it scrolls up, the end is the last row's; when it scrolls down, the first one's.
    Text:
    cmp word [bp+0], 0
    je FindEnd
    mov dh, ch
    FindEnd:
    mov bh, [DisplayPage]
    xor bl, bl
    call FindTextPlace

    ; After the last column.
    inc bx
    inc bx

    ; [BP] is where the last row ends. The direction is at [BP+4] now, the window's first row and column at [BP+18] and
    ; its last ones at [BP+16].
    push bx
    mov bp, sp
    xor ch, ch
    cmp word [bp+4], 0
    je FindStart
    mov ch, [bp+17]
    sub ch, [bp+19]

    ; DI: the first row to write.
    FindStart:
    mov dx, [bp+18]
    add dh, ch
    mov bh, [DisplayPage]
    xor bl, bl
    call FindTextPlace
    mov di, bx

    ; How many rows less 1.
    mov dh, [bp+17]
    sub dh, [bp+19]
    cmp dh, 0
    jne FindSource
    jmps ClearRow
.if VERSION = 1
    nop
.endif

    ; SI: the row to move there, AL rows below, or above when it scrolls down.
    FindSource:
    mov dx, [bp+18]
    add dh, ch
    cmp word [bp+4], 0
    jne SourceAbove
    add dh, al
    jmps HaveSource
    SourceAbove:
    sub dh, al
    HaveSource:
    mov bh, [DisplayPage]
    xor bl, bl
    call FindTextPlace
    mov si, bx
.if VERSION = 2
    ; A color adapter makes snow, so its picture goes off meanwhile.
    test byte [BoardFlags], COLOR_CARD
    je MoveRow0
    call HidePicture
.endif

    ; 0 rows: clear it all.
    MoveRow0:
    xor cx, cx
    cmp al, 0
    je ClearRow
    MoveRow:
    push si
    push di
    push ds
    push ax
    mov ax, es
    mov ds, ax
    pop ax
    mov cl, ah
    rep
    movsw
    pop ds
    cmp si, [bp+0]
    je Moved
    pop di
    pop si
    call NextTextRow
    jmps MoveRow
    Moved:
    pop di
    pop si
    call NextTextRow

    ; The rows that are left are blanks of the color in BH, at [BP+21] now.
    ClearRow:
    push si
    push di
    mov cl, ah
    push ax
    mov al, 32
    mov ah, [bp+21]
    rep
    stosw
    pop ax
    cmp di, [bp+0]
    je Cleared
    pop di
    pop si
    call NextTextRow
    jmps ClearRow
    Cleared:
    pop di
    pop si
.if VERSION = 2
    test byte [BoardFlags], COLOR_CARD
    je Drop
    call ShowPicture
.endif
    Drop:
    pop bx
    Return:
    ret
.endproc

;; Function 7 of <DisplayServices>.
;; In: AL = how many rows, or 0 to clear the window, CH = the window's first row, CL = its first column, DH = its last
;;     row, DL = its last column, BH = the color of the new rows
.proc ScrollDown
    push ax
    mov bp, sp
    mov word [bp+0], 1
    call ScrollWindow
    pop bx
    jmp RestoreRegisters
.endproc

;; Function 8 of <DisplayServices>: reads what is at the cursor.
;; In: BH = the page
;; Out: AL = the character, AH = its color, or in a graphics mode as <ReadGraphicsCharacter> has them
.proc ReadCharacter
    call CheckGraphics
    jae Text
    xor bl, bl
    call GetCursorPlace
    call ReadGraphicsCharacter
    jmps Return
    Text:
    mov bl, 1
    call FindTextPlace
.if VERSION = 2
    ; A color adapter makes no snow during a retrace.
    test byte [BoardFlags], COLOR_CARD
    je Read
    call CheckSnow
    jae Read
    mov dx, VideoArray
    WaitForPicture:
    in al, dx
    shr al, 1
    jb WaitForPicture
    cli
    WaitForRetrace:
    in al, dx
    shr al, 1
    jae WaitForRetrace
.endif
    Read:
    es
    mov ax, [bx]
    sti
    Return:
    jmp RestoreRegisters
.endproc

;; Function 9 of <DisplayServices>: writes a character with a color from the cursor on.
;; In: AL = the character, BL = the color, BH = the page, CX = how often
.proc WriteWithAttribute
    xor dl, dl
    jmps WriteRepeated
.endproc

;; Function 10 of <DisplayServices>: writes a character from the cursor on, and leaves the colors in the text modes.
;; In: AL = the character, BL = the color for a graphics mode, BH = the page, CX = how often
.proc WriteCharacter
    mov dl, $FF
    ; Falls into <WriteRepeated>.
.endproc

;; Writes for <WriteWithAttribute> and <WriteCharacter>.
;; In: DL = 0 to write the color as well, AL = the character, BL = the color, BH = the page, CX = how often
.proc WriteRepeated
    or cx, cx
    je Return
    mov ah, bl
    call CheckGraphics
    jae Text
    xor bl, bl
    call GetCursorPlace
    call WriteGraphicsCharacter
    jmps Return
    Text:
    push dx
    mov bp, sp
    mov bl, 1
    call FindTextPlace
    mov di, bx
    mov bl, al
    cmp byte [bp+0], 0
.if VERSION = 2
    jne NextCharacter

    ; The character and its color, during a retrace if there is a color adapter.
    NextWithColor:
    test byte [BoardFlags], COLOR_CARD
    je PutWithColor
    call CheckSnow
    jae PutWithColor
    mov dx, VideoArray
    WaitForPicture:
    in al, dx
    shr al, 1
    jb WaitForPicture
    cli
    WaitForRetrace:
    in al, dx
    shr al, 1
    jae WaitForRetrace
.else
    jne PutCharacter
.endif
    PutWithColor:
    mov al, bl
    stosw
    sti
.if VERSION = 2
    loop NextWithColor
    jmps Drop

    ; The character alone.
    NextCharacter:
    test byte [BoardFlags], COLOR_CARD
    je PutCharacter
    call CheckSnow
    jae PutCharacter
    mov dx, VideoArray
    WaitForPicture2:
    in al, dx
    shr al, 1
    jb WaitForPicture2
    cli
    WaitForRetrace2:
    in al, dx
    shr al, 1
    jae WaitForRetrace2
.else
    loop PutWithColor
    jmps Drop
.endif
    PutCharacter:
    mov al, bl
    stosb
    sti
    inc di
.if VERSION = 2
    loop NextCharacter
.else
    loop PutCharacter
.endif
    Drop:
    pop bx
    Return:
    jmp RestoreRegisters
.endproc

;; Function 11 of <DisplayServices>: the background and the border, or which colors modes 4 to 6 and 10 have.
;; In: BH = 0 for the background and the border, or in mode 6 the dots, BL = their color; or BH = 1 for the other
;;     colors, BL = 0 for green, red and brown, or 1 for cyan, magenta and white
.proc SetColors
    mov dx, ColorPort
    mov al, [ColorRegister]
    cmp bh, 0
    jne OtherColors
.if VERSION = 2
    ; An adapter on the bus has only <ColorPort>.
    cmp byte [DisplayMode], 7
    je FarRegister
    test byte [BoardFlags], COLOR_CARD
    je BoardColors
    FarRegister:
    jmps PutColor
.endif

    ; In modes 8 to 10 color 0 of the palette is the background.
    BoardColors:
    cmp byte [DisplayMode], 8
    jb MaybeBorder
    mov bh, bl
    mov bl, 0
    call SetPaletteRegister
    mov bl, bh

    ; The border, but in mode 6 there is none.
    MaybeBorder:
    cmp byte [DisplayMode], 6
    je HaveRegister
    mov dx, VideoArray
    mov al, BORDER_COLOR
    out dx, al
    mov al, bl
    add dx, 4
    out dx, al
    xor al, al
    sub dx, 4
    out dx, al
    HaveRegister:
    mov dx, ColorPort
    mov al, [ColorRegister]
    PutColor:
    and al, $E0
    and bl, $1F
    or al, bl
    jmps MaybeMode10
    OtherColors:
    and al, $DF
    cmp bl, 0
    je MaybeMode10
    or al, $20
    MaybeMode10:
    cmp byte [DisplayMode], 10
    jne PutRegister
    mov al, 0
    PutRegister:
    out dx, al
    mov [ColorRegister], al

    ; Mode 10 has its colors in the palette: 0, 3, 5 and 15, or 0, 2, 4 and 6.
    cmp byte [DisplayMode], 10
    jne Return
    cmp bl, 0
    je FirstColors
    mov bx, $0301
    call SetPaletteRegister
    mov bx, $0502
    call SetPaletteRegister
    mov bx, $0F03
    call SetPaletteRegister
    jmps EndArray
.if VERSION = 1
    nop
.endif
    FirstColors:
    mov bx, $0201
    call SetPaletteRegister
    mov bx, $0402
    call SetPaletteRegister
    mov bx, $0603
    call SetPaletteRegister
    EndArray:
    mov dx, VideoArray
    xor al, al
    out dx, al
    Return:
    jmp RestoreRegisters
.endproc

;; Function 12 of <DisplayServices>.
;; In: CX = the column, DX = the line, AL = the color, with bit 7 set to turn the bits over that it has
.proc WriteDot
    call FindDot
    jb Return
    cmp byte [DisplayMode], 8
    je FourBits
    cmp byte [DisplayMode], 9
    je FourBits
    cmp byte [DisplayMode], 10
    je Mode10

    ; The color's bits take the dot's place.
    Put:
    mov ah, al
    and al, dl
    shl al, cl
    test ah, $80
    jne Turn
    rol dh, cl
    es
    and [bx], dh
    es
    or [bx], al
    jmp RestoreRegisters
    Turn:
    es
    xor [bx], al
    Return:
    jmp RestoreRegisters

    ; Four bits for a dot in modes 8 and 9.
    FourBits:
    mov dx, $F00F
    jmps Put

    ; A dot has two bytes in mode 10: the first has the color's low bit, and the second its high one.
    Mode10:
    mov dx, $FE01
    mov ah, al
    and al, dl
    shl al, cl
    test ah, $80
    jne TurnLow
    rol dh, cl
    es
    and [bx], dh
    es
    or [bx], al
    jmps PutHigh
.if VERSION = 1
    nop
.endif
    TurnLow:
    es
    xor [bx], al
    PutHigh:
    mov al, ah
    shr al, 1
    and al, dl
    shl al, cl
    test ah, $80
    jne TurnHigh
    es
    and [bx+1], dh
    es
    or [bx+1], al
    jmp RestoreRegisters
    TurnHigh:
    es
    xor [bx+1], al
    jmp RestoreRegisters
.endproc

;; Function 13 of <DisplayServices>.
;; In: CX = the column, DX = the line
;; Out: AL = the dot's color
.proc ReadDot
    call FindDot
    jb Return
    cmp byte [DisplayMode], 8
    je FourBits
    cmp byte [DisplayMode], 9
    je FourBits
    cmp byte [DisplayMode], 10
    je Mode10
    Read:
    es
    mov al, [bx]
    shr al, cl
    and al, ah
    Return:
    jmp RestoreRegisters
    FourBits:
    mov ah, 15
    jmps Read

    ; The color's low bit is in the first byte, and its high one in the second.
    Mode10:
    mov ah, 1
    es
    mov al, [bx]
    shr al, cl
    and al, ah
    es
    mov dl, [bx+1]
    shr dl, cl
    and dl, ah
    shl dl, 1
    or al, dl
    jmp RestoreRegisters
.endproc

;; Function 14 of <DisplayServices>: writes a character at the cursor and moves that, over the ends of rows and with a
;; scroll at the bottom. <BELL>, <BACKSPACE>, <LINE_FEED> and <CARRIAGE_RETURN> do what they say.
;; In: AL = the character, BL = its color in a graphics mode
;; Out: AL = the character
.proc WriteTerminal
    push ax
    mov cl, bl
    call GetShownPage
    call GetCursorPlace
    cmp al, BELL
    jne NotBell
    call Beep
    jmp Done
    NotBell:
    cmp al, CARRIAGE_RETURN
    jne NotReturn
    xor dl, dl
    jmps Put
.if VERSION = 1
    nop
.endif
    NotReturn:
    cmp al, BACKSPACE
    jne NotBackspace

    ; Back a column, or to the end of the row above.
    dec dl
    jge FarPut
    cmp dh, 0
    jg RowAbove
    xor dl, dl
    FarPut:
    jmps Put
.if VERSION = 1
    nop
.endif
    RowAbove:
    dec dh
    add dl, [Columns]
    jmps Put
.if VERSION = 1
    nop
.endif
    NotBackspace:
    cmp al, LINE_FEED
    jne Character
    cmp dh, 24
    jne NextRow

    ; The new row is black, or has the color of what is at the cursor.
    Scroll:
    call CheckGraphics
    jae TextColor
    mov ah, 0
    jmps ScrollScreen
    TextColor:
    mov bp, sp
    call GetShownPage
    mov ah, 8
    int $10
    ScrollScreen:
    mov bh, ah
    mov ah, 6
    mov al, 1
    xor cx, cx
    mov dl, [Columns]
    dec dl
    int $10
    jmps Done
.if VERSION = 1
    nop
.endif
    NextRow:
    inc dh
    jmps Put
.if VERSION = 1
    nop
.endif

    ; At the row's end the cursor goes to the next one.
    Character:
    mov ah, 10
    mov bl, cl
    mov cx, 1
    int $10
    inc dl
    cmp dl, [Columns]
    jne Put
    xor dl, dl
    cmp dh, 24
    jne NextRowStart
    mov bp, sp
    push ax
    push cx
    push dx
    call GetShownPage
    call PlaceCursor
    pop dx
    pop cx
    pop ax
    jmps Scroll
    NextRowStart:
    inc dh
    Put:
    mov bp, sp
    call GetShownPage
    call PlaceCursor
    Done:
    pop ax
    jmps EndDisplayServices
.endproc

;; Function 15 of <DisplayServices>.
;; Out: AL = <DisplayMode>, AH = <Columns>, BH = the shown page
.proc ReadMode
    mov ax, [Columns]
    mov ah, al
    mov al, [DisplayMode]
    mov bh, [DisplayPage]
    mov bp, sp
    mov [bp+14], bx
    ; Falls into <EndDisplayServices>.
.endproc

;; Ends <DisplayServices>.
.proc EndDisplayServices
    jmp RestoreRegisters
.endproc

.if VERSION = 1
;; Function 16 of <DisplayServices>: changes the board's palette and border. There is no answer when a color or a
;; function isn't there, as the flags of the caller come back.
;; In: AL = 0 to change a color, BL = the color, BH = the one to show instead; or AL = 1 to change the border, BH = its
;;     color; or AL = 2 to change all, ES:DX = 16 colors and the border's, a byte each
.proc SetPalette
    cmp al, 3
    jb Good
    FarBad:
    jmp Bad
    Good:
    cmp al, 0
    jne NotOneColor

    ; Mode 6 shows color 1 as color 15 of the palette.
    cmp byte [DisplayMode], 6
    jne NotMode6
    cmp bl, 1
    jne Change
    mov bl, 15
    jmps Change
    nop

    ; Modes 4 and 5 show colors 1 to 3 as 11, 13 and 15, or as 10, 12 and 14.
    NotMode6:
    jae Change
    cmp byte [DisplayMode], 4
    jb Change
    mov al, [ColorRegister]
    and al, $20
    je FirstColors
    cmp bl, 1
    jne Not1
    mov bl, 11
    jmps Change
    nop
    Not1:
    cmp bl, 2
    jne Not2
    mov bl, 13
    jmps Change
    nop
    Not2:
    cmp bl, 3
    jne Change
    mov bl, 15
    jmps Change
    nop
    FirstColors:
    cmp bl, 1
    jne FirstNot1
    mov bl, 10
    jmps Change
    nop
    FirstNot1:
    cmp bl, 2
    jne FirstNot2
    mov bl, 12
    jmps Change
    nop
    FirstNot2:
    cmp bl, 3
    jne Change
    mov bl, 14
    Change:
    call SetPaletteRegister
    jb Bad
    jmps Done
    nop

    ; The border shows in the first modes only when it is asked for.
    NotOneColor:
    push ax
    cmp byte [DisplayMode], 7
    jae HaveBorder

    ; DX was the place of the colors, so for AL = 2 they come from offset $3DE in these modes. Version 2 keeps it.
    mov dx, VideoArray
    mov al, ARRAY_MODE
    out dx, al
    add dx, 4
    mov al, 4
    out dx, al

    ; AL = 1: the border.
    HaveBorder:
    pop ax
    cmp al, 1
    jne ChangeAll
    mov al, BORDER_COLOR
    mov dx, VideoArray
    out dx, al
    mov al, bh
    add dx, 4
    out dx, al
    jmps Done
    nop

    ; AL = 2: a color at each vertical retrace, and then the border.
    ChangeAll:
    mov bl, PALETTE
    mov si, dx
    mov dx, VideoArray
    mov cx, 16
    NextColor:
    push dx
    mov dx, VideoArray
    WaitForPicture:
    in al, dx
    test al, 8
    jne WaitForPicture
    cli
    WaitForRetrace:
    in al, dx
    test al, 8
    je WaitForRetrace
    pop dx
    mov al, bl
    out dx, al
    es
    mov al, [si]
    add dx, 4
    out dx, al
    sti
    inc si
    sub dx, 4
    xor al, al
    out dx, al
    inc bl
    loop NextColor
    mov al, BORDER_COLOR
    out dx, al
    add dx, 4
    es
    mov al, [si]
    out dx, al
    Done:
    mov dx, VideoArray
    xor al, al
    out dx, al
    clc
    Return:
    jmp EndDisplayServices
    Bad:
    stc
    jmp EndDisplayServices
.endproc
.endif

.if VERSION = 2

;; Function 16 of <DisplayServices>: changes the board's palette and border. There is no answer when a color or a
;; function isn't there, as the flags of the caller come back.
;; In: AL = 0 to change a color, BL = the color, BH = the one to show instead; or AL = 1 to change the border, BH = its
;;     color; or AL = 2 to change all, ES:DX = 16 colors and the border's, a byte each
.proc SetPalette
    ; An adapter on the bus has no palette.
    cmp byte [DisplayMode], 7
    je FarBad
    test byte [BoardFlags], COLOR_CARD
    jne FarBad
    cmp al, 3
    jb Good
    FarBad:
    jmp Bad
    Good:
    cmp al, 0
    jne NotOneColor

    ; Mode 6 shows color 1 as color 15 of the palette.
    cmp byte [DisplayMode], 6
    jne NotMode6
    cmp bl, 1
    jne Change
    mov bl, 15
    jmps Change

    ; Modes 4 and 5 show colors 1 to 3 as 11, 13 and 15, or as 10, 12 and 14.
    NotMode6:
    jae Change
    cmp byte [DisplayMode], 4
    jb Change
    mov al, [ColorRegister]
    and al, $20
    je FirstColors
    cmp bl, 1
    jne Not1
    mov bl, 11
    jmps Change
    Not1:
    cmp bl, 2
    jne Not2
    mov bl, 13
    jmps Change
    Not2:
    cmp bl, 3
    jne Change
    mov bl, 15
    jmps Change
    FirstColors:
    cmp bl, 1
    jne FirstNot1
    mov bl, 10
    jmps Change
    FirstNot1:
    cmp bl, 2
    jne FirstNot2
    mov bl, 12
    jmps Change
    FirstNot2:
    cmp bl, 3
    jne Change
    mov bl, 14
    Change:
    call SetPaletteRegister
    jb Bad
    jmps Done

    ; The border shows in the first modes only when it is asked for.
    NotOneColor:
    push ax
    cmp byte [DisplayMode], 7
    jae HaveBorder
    push dx
    mov dx, VideoArray
    mov al, ARRAY_MODE
    out dx, al
    add dx, 4
    mov al, 4
    out dx, al
    pop dx

    ; AL = 1: the border.
    HaveBorder:
    pop ax
    cmp al, 1
    jne ChangeAll
    mov al, BORDER_COLOR
    mov dx, VideoArray
    out dx, al
    mov al, bh
    add dx, 4
    out dx, al
    jmps Done

    ; AL = 2: a color at each vertical retrace, and then the border.
    ChangeAll:
    mov bl, PALETTE
    mov si, dx
    mov dx, VideoArray
    mov cx, 16
    NextColor:
    push dx
    mov dx, VideoArray
    WaitForPicture:
    in al, dx
    test al, 8
    jne WaitForPicture
    cli
    WaitForRetrace:
    in al, dx
    test al, 8
    je WaitForRetrace
    pop dx
    mov al, bl
    out dx, al
    es
    mov al, [si]
    add dx, 4
    out dx, al
    sti
    inc si
    sub dx, 4
    xor al, al
    out dx, al
    inc bl
    loop NextColor
    mov al, BORDER_COLOR
    out dx, al
    add dx, 4
    es
    mov al, [si]
    out dx, al
    Done:
    mov dx, VideoArray
    xor al, al
    out dx, al
    clc
    Return:
    jmp RestoreRegisters
    Bad:
    stc
    jmps Return
.endproc
.endif

.if VERSION = 1

;; Changes a color of the palette, at the next vertical retrace.
;; In: BL = the color to change, 0 to 15, BH = the color to show instead
;; Out: carry = set when BL is above 15
;; Keeps: BX, CX
.proc SetPaletteRegister
    mov dx, VideoArray
    mov al, bl
    cmp al, PALETTE
    jae BadColor
    push ax
    push dx
    mov dx, VideoArray
    WaitForPicture:
    in al, dx
    test al, 8
    jne WaitForPicture
    cli
    WaitForRetrace:
    in al, dx
    test al, 8
    je WaitForRetrace
    pop dx
    pop ax
    add al, PALETTE
    out dx, al
    add dx, 4
    mov al, bh
    out dx, al
    sti
    clc
    ret
    BadColor:
    stc
    Return:
    ret
.endproc
.endif

;; Out: BH = the shown page, or 0 in a graphics mode, BL = the same
;; Keeps: AX, CX, DX, SI, DI, BP
.proc GetShownPage
    mov bl, [DisplayPage]
    cmp byte [DisplayMode], 4
    jl HavePage
    xor bl, bl
    HavePage:
    mov bh, bl
.if VERSION = 2
    Return:
.endif
    ret
.endproc

.if VERSION = 1

;; Writes a pair of the 6845's registers.
;; In: BH = the first one's number, BL = the other's, CH = the value for the first one, CL = the one for the other
;; Keeps: AH, BX, CX
.proc WriteCrtc
    mov dx, [CrtcPort]
    mov al, bh
    out dx, al
    inc dx
    mov al, ch
    out dx, al
    dec dx
    mov al, bl
    out dx, al
    inc dx
    mov al, cl
    out dx, al
    ret
.endproc

;; Finds a dot for <ReadDot> and <WriteDot>.
;; In: CX = the column, DX = the line
;; Out: ES:BX = its byte, CL = how many bits are to the right of the dot in its byte, AH = the bits of a dot, at the
;;     byte's right, but only two of the four in modes 8 and 9, DL = the same, DH = the other bits, carry = set when
;;     there is no such dot
;; Keeps: AL
.proc FindDot
    push ax
    mov ax, MONOCHROME_MEMORY
    mov es, ax
    pop ax
    cmp dx, $00C7
    ja NoDot
    mov ah, [DisplayMode]
    cmp ah, 4
    je Columns320
    cmp ah, 5
    je Columns320
    cmp ah, 6
    je OneBit
    cmp ah, 8
    je Mode8
    cmp ah, 9
    je Columns320
    cmp ah, 10
    je OneBit
    NoDot:
    stc
    jmps Return
    Mode8:
    cmp cx, $009F
    ja NoDot
    jmps TwoBits
    nop
    Columns320:
    cmp cx, $013F
    ja NoDot
    TwoBits:
    call FindDotPlace
    mov ah, 3
    mov dx, $FC03
    jmps Found
    OneBit:
    cmp cx, $027F
    ja NoDot
    call FindDotPlace
    mov ah, 1
    mov dx, $FE01
    Found:
    clc
    Return:
    ret
.endproc
.endif

;; Out: carry = set in a graphics mode
;; Keeps: AX, BX, CX, DX, SI, DI, BP
.proc CheckGraphics
    cmp byte [DisplayMode], 7
    je Text
    cmp byte [DisplayMode], 4
    jl Text
    stc
    ret
    Text:
    clc
    ret
.if VERSION = 2
    .res $FFA6E-*, $FF
.endif
.endproc

.if VERSION = 1

;; The palette for a monochrome monitor: 7 for the dark colors from 1 on, and 15 for the bright ones from 9 on.
GrayColors:
    .byte $00, $07, $07, $07, $07, $07, $07, $07, $08, $0F, $0F, $0F, $0F, $0F, $0F, $0F
    .res $FFA6E-*
.endif
