; retrocore: style=strict

;; The display's services: interrupt $10, and setting the mode.

;; The routines of interrupt $10's functions 0 to 16.
;; Also: M0010 (PCJR83)
DisplayFunctions:
    .word SetMode-ROM_BASE
    .word SetCursorShape-ROM_BASE
    .word MoveCursor-ROM_BASE
    .word ReadCursor-ROM_BASE
    .word ReadPen-ROM_BASE
    .word ShowPage-ROM_BASE
    .word ScrollUp-ROM_BASE
    .word ScrollDown-ROM_BASE
    .word ReadCharacter-ROM_BASE
    .word WriteWithAttribute-ROM_BASE
    .word WriteCharacter-ROM_BASE
    .word SetColors-ROM_BASE
    .word WriteDot-ROM_BASE
    .word ReadDot-ROM_BASE
    .word WriteTerminal-ROM_BASE
    .word ReadMode-ROM_BASE
    .word SetPaletteRegisters-ROM_BASE

;; Interrupt $10: the display's services. Another function does nothing. BX, CX and DX are kept too, except by functions
;; 3, 4, 15 and, for the page registers, 5, which give something back in them. BP is kept except by 6 and 7 in text, by
;; 8 in graphics, and by 14 when it scrolls text.
;; In: AH = the function: 0 to set a mode, 1 the cursor's shape, 2 its place, 3 to read its place, 4 to read the light
;; pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write characters, 10 to write
;; them without their colors, 11 to set a color, 12 to write a dot, 13 to read one, 14 to write to a terminal, 15 to
;; read the mode, 16 to set the palette
;; Keeps: SI, DI, DS, ES
;; Also: VIDEO_IO (PCJR83)
.proc DisplayServices
    sti
    cld
    push es
    push ds
    push dx
    push cx
    push bx
    push si
    push di
    push ax
    mov al, ah
    xor ah, ah
    shl ax, 1
    mov si, ax
    cmp ax, $0022
    jb InRange
    pop ax
    jmp ReturnFromDisplay
    InRange:
    call SetDataSegment
    mov ax, $B800

    ; In the modes of 32K the display's memory is where <PageRegister> says that the CPU's window is: its page of 16K,
    ; times $0400 for the segment. The window at $B8000 shows only 16K.
    cmp byte [DisplayMode], 9
    jc HaveSegment
    mov ah, [PageRegisterValue]
    and ah, SEEN_PAGES
    shr ah, 1
    HaveSegment:
    mov es, ax
    pop ax
    mov ah, [DisplayMode]
    cs
    jmp word [si+DisplayFunctions-ROM_BASE]
.endproc

;; The bytes that a page takes, for each mode.
;; Also: M0050 (PCJR83)
PageLengths:
    .word 2048
    .word 2048
    .word 4096
    .word 4096
    .word 16384
    .word 16384
    .word 16384
    .word 0
    .word 16384
    .word 32768
    .word 32768

;; The characters in a line, for each mode.
;; Also: M0060 (PCJR83)
ColumnCounts:
    .byte 40, 40, 80, 80, 40, 40, 80, 0, 20, 40, 80

;; The video gate array's registers 0 to 3 for each mode: the first mode register, the mask of the colors, the border
;; and the second mode register.
;; Also: M0070 (PCJR83)
ArrayModes:
    .byte $0C, $0F, 0, 2
    .byte $08, $0F, 0, 2
    .byte $0D, $0F, 0, 2
    .byte $09, $0F, 0, 2
    .byte $0A, $03, 0, 0
    .byte $0E, $03, 0, 0
    .byte $0E, $01, 0, 8
    .byte $00, $00, 0, 0
    .byte $1A, $0F, 0, 0
    .byte $1B, $0F, 0, 0
    .byte $0B, $03, 0, 0

;; The first registers of the palette for two colors: white on black, and black on white.
;; Also: M0072 (PCJR83)
TwoColorPalettes:
    .byte 0, $0F, 0, 0
    .byte $0F, 0, 0, 0

;; The palette for four colors: black, green, red and brown.
;; Also: M0074 (PCJR83)
GreenPalette:
    .byte 0, 2, 4, 6

;; The other palette for four colors: black, cyan, magenta and white.
;; Also: M0075 (PCJR83)
CyanPalette:
    .byte 0, 3, 5, $0F

;; Function 0: sets the display's mode, and clears its memory. Another mode, or one that needs 128K on a machine without
;; it, becomes mode 0.
;; In: AL = the mode, 0 to 6 or 8 to 10; with bit 7 set, the memory isn't cleared
;; Also: SET_MODE (PCJR83)
.proc SetMode
    push ax
    and al, $7F
    cmp al, 7
    je UseMode0
    cmp al, $0B
    jc CheckMemory
    UseMode0:
    mov al, 0
    CheckMemory:
    cmp al, 2
    je NeedsBoth
    cmp al, 3
    je NeedsBoth
    cmp al, 9
    jc HaveMode
    NeedsBoth:
    cmp word [AllMemory], 128
    jnc HaveMode
    mov al, 0
    HaveMode:
    mov dx, COLOR_CRTC
    mov ah, al
    mov [DisplayMode], al
    mov [CrtcPort], dx
    mov di, ax
    mov dx, DisplayControl
    in al, dx                           ; its next byte is a register's number
    xor al, al
    out dx, al
    mov al, [ModeRegister]
    and al, $F7                         ; the picture off
    out dx, al
    mov ax, di
    mov ah, $10
    mov bx, TwoColorPalettes-ROM_BASE
    cmp al, 6
    je FourColors
    mov bx, CyanPalette-ROM_BASE
    cmp al, 5
    je FourColors
    cmp al, 4
    je FourColors
    cmp al, $0A
    jne AllColors
    FourColors:
    mov cx, 4
    NextColor:
    mov al, ah
    out dx, al
    cs
    mov al, [bx]
    out dx, al
    inc ah
    inc bx
    loop NextColor
    jmps SetPageMode
    AllColors:
    mov cx, 16

    ; 16 colors: each register gets its own number.
    NextOwnColor:
    mov al, ah
    out dx, al
    out dx, al
    inc ah
    loop NextOwnColor
    SetPageMode:
    mov ax, di

    ; Bits 6 and 7 of <PageRegister> say how the 6845 finds a line: 0 for text, 1 for 16K of graphics and 3 for 32K.
    xor bl, bl
    cmp al, 4
    jc HaveBits
    mov bl, $40
    cmp al, 9
    jc HaveBits
    mov bl, $C0
    HaveBits:
    mov dx, PageRegister
    mov al, [PageRegisterValue]
    and al, $3F
    or al, bl
    out dx, al
    mov [PageRegisterValue], al
    mov ax, di
    xor ah, ah
    mov cx, 4
    mul cx
    mov bx, ax
    add bx, ArrayModes-ROM_BASE
    cs
    mov ah, [bx]
    cs
    mov al, [bx+2]
    mov si, ax
    cli

    ; The gate array reads all of the memory and so refreshes it. While it is held in reset nobody does, so the memory
    ; is read just before and after, and no program or interrupt may use it meanwhile.
    call ReadAllMemory
    mov al, $10                         ; no NMI, and nothing holds the CPU
    out NmiMask, al
    mov dx, DisplayControl
    mov al, 4
    out dx, al
    mov al, 2                           ; the reset that waits for a cycle's end
    out dx, al
    mov ax, si
    and ah, $F7                         ; the picture stays off
    xor al, al
    out dx, al
    xchg ah, al
    out dx, al
    mov al, 4
    out dx, al
    xor al, al
    out dx, al
    mov al, $80
    out NmiMask, al
    call ReadAllMemory
    sti
    jmps AfterRegister0
    NextArrayRegister:
    mov al, ah
    out dx, al
    cs
    mov al, [bx]
    out dx, al
    AfterRegister0:
    inc bx
    inc ah
    loop NextArrayRegister

    ; The page that shows and the CPU's: the last 32K of the 128K for both, the last 16K, or those of 64K.
    mov dx, PageRegister
    mov al, [PageRegisterValue]
    and al, $C0
    mov bl, $36
    test al, $80
    jnz HavePages
    mov bl, $3F
    cmp word [AllMemory], 128
    jnc HavePages
    mov bl, $1B
    HavePages:
    or al, bl
    out dx, al
    mov [PageRegisterValue], al
    mov ax, si
    mov [ModeRegister], ah
    mov [ColorRegister], al
    ; The board has a bit for text too.
    in al, BoardControl
    and al, $FB
    test ah, 2
    jnz HaveBoardBit
    or al, 4
    HaveBoardBit:
    out BoardControl, al
    push ds
    xor ax, ax
    mov ds, ax

    ; The 6845's registers: a row for each of 40 columns, 80 columns, 16K of graphics and 32K.
    lds bx, [ModeTableVector]
    mov ax, di
    mov cx, $0010
    nop
    cmp ah, 2
    jc HaveRow
    add bx, cx
    cmp ah, 4
    jc HaveRow
    add bx, cx
    cmp ah, 9
    jc HaveRow
    add bx, cx
    HaveRow:
    push ax
    mov al, [bx+2]
    mov di, [bx+10]
    push ds
    call SetDataSegment
    mov [PictureColumn], al
    mov [CursorShape], di
    push ax
    mov al, [RepeatDelay]               ; the screen is where the table puts it
    and al, $0F
    mov [RepeatDelay], al
    pop ax
    pop ds
    xor ah, ah
    mov dx, COLOR_CRTC
    NextRegister:
    mov al, ah
    out dx, al
    inc dx
    inc ah
    mov al, [bx]
    out dx, al
    inc bx
    dec dx
    loop NextRegister
    pop ax
    pop ds
    xor di, di
    mov [PageStart], di
    mov byte [DisplayPage], 0
    pop dx
    and dl, $80
    jnz ShowPicture
    mov dx, $B800
    mov cx, 8192
    cmp al, 9
    jc HaveMemory
    shl cx, 1
    mov dx, $1800                       ; the last 32K of 128K
    HaveMemory:
    mov es, dx
    cmp al, 4
    mov ax, ' '+15*256                  ; blanks, bright white on black
    jc Clear
    xor ax, ax
    Clear:
    rep
    stosw
    ShowPicture:
    mov dx, DisplayControl
    xor al, al
    out dx, al
    mov al, [ModeRegister]
    out dx, al
    xor bh, bh
    mov bl, [DisplayMode]
    cs
    mov al, [bx+ColumnCounts-ROM_BASE]
    xor ah, ah
    mov [Columns], ax
    shl bx, 1
    cs
    mov cx, [bx+PageLengths-ROM_BASE]
    mov [PageLength], cx
    mov cx, 8
    mov di, CursorPositions
    push ds
    pop es
    xor ax, ax
    rep
    stosw
    ; Falls into <ReturnFromDisplay>.
.endproc

;; The end of interrupt $10's functions.
;; Also: VIDEO_RETURN (PCJR83)
.proc ReturnFromDisplay
    pop di
    pop si
    pop bx
    KeepResult:
    pop cx
    pop dx
    pop ds
    pop es
    iret
.endproc
