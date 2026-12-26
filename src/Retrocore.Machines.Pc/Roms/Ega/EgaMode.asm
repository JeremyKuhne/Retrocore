; retrocore: style=strict

;; Setting a mode.

;; Interrupt $10, AH = 0: sets a mode, on the EGA or on the other adapter. The first display in <Equipment> and the
;; EGA's monitor say which: a monochrome one is the EGA's when it has such a monitor, and a color one when it hasn't. A
;; mode for the other adapter goes to the PC's own services.
;; In: AL = the mode, with bit 7 set to keep what is in the memory
;; Also: AH0 (EGATR84)
.proc SetMode
    cli
    mov word [FontVector], SmallFont-EGA_BASE
    mov [FontVector+2], cs
    sti
    and byte [EgaState], <~(OTHER_ADAPTER|WAIT_FOR_RETRACE)
    push ax
    test byte [EgaState], MONOCHROME_MONITOR
    je ColorMonitor

    ; The EGA has a monochrome monitor. Any other first display is a CGA's.
    mov ax, [Equipment]
    and al, DISPLAY_BITS
    cmp al, DISPLAY_MONOCHROME
    je EgaMonochrome

    ; The CGA sets the mode. Its 80 columns of text need the wait for the picture to be off.
    mov byte [LastRow], 24
    mov word [CharacterHeight], 8
    pop ax
    or byte [EgaState], OTHER_ADAPTER
    cmp al, 1
    jbe OtherSetsMode
    cmp al, 4
    jae OtherSetsMode
    or byte [EgaState], WAIT_FOR_RETRACE
    OtherSetsMode:
    int $42
    jmp ReturnFromDisplay

    ; The EGA has a color monitor. A monochrome first display is an MDA's.
    ColorMonitor:
    mov ax, [Equipment]
    and al, DISPLAY_BITS
    cmp al, DISPLAY_MONOCHROME
    jne EgaColor

    ; The MDA sets the mode.
    mov byte [LastRow], 24
    mov word [CharacterHeight], 14
    pop ax
    int $42
    mov word [CursorShape], $0B0C       ; lines 11 and 12
    or byte [EgaState], OTHER_ADAPTER
    jmp ReturnFromDisplay

    ; The EGA's, with a monochrome monitor: mode 7, or 15 when that is asked for.
    EgaMonochrome:
    pop ax
    push ax
    mov dh, EGA_PORTS
    and al, MEMORY_KEPT
    and byte [EgaState], <~MEMORY_KEPT
    or [EgaState], al
    pop ax
    and al, <~MEMORY_KEPT
    cmp al, $0F
    je HaveMode
    mov al, 7
    HaveMode:
    mov [DisplayMode], al
    mov dl, <MonochromeCrtc
    mov [CrtcPort], dx
    jmps HavePort
    nop

    ; The EGA's, with a color monitor: any mode.
    EgaColor:
    pop ax
    push ax
    mov dh, EGA_PORTS
    and al, MEMORY_KEPT
    and byte [EgaState], <~MEMORY_KEPT
    or [EgaState], al
    pop ax
    and al, <~MEMORY_KEPT
    mov [DisplayMode], al
    mov dl, <ColorCrtc
    mov [CrtcPort], dx

    ; Page 0, and the cursors of all eight pages at the top left.
    HavePort:
    mov word [PageStart], 0
    mov byte [DisplayPage], 0
    mov cx, 8
    mov di, CursorPositions
    push ds
    pop es
    sub ax, ax
    rep
    stosw

    ; The mode's sizes.
    call FindModeValues
    es
    mov al, [bx]
    sub ah, ah
    mov [Columns], ax
    es
    mov al, [bx+VALUES_LAST_ROW]
    mov [LastRow], al
    es
    mov al, [bx+VALUES_HEIGHT]
    sub ah, ah
    mov [CharacterHeight], ax
    es
    mov ax, [bx+VALUES_PAGE_LENGTH]
    mov [PageLength], ax

    ; The text modes get their characters: the set of 14 lines for a monochrome monitor or an Enhanced Color Display,
    ; else the one of 8.
    sub bx, bx                          ; block 0
    mov al, 1
    mov ah, [DisplayMode]
    cmp ah, 7
    je LoadSet
    cmp ah, 3
    ja SetEga
    call IsEnhanced
    jb LoadSet
    mov al, 2
    LoadSet:
    call LoadCharacterSet
    call SetDataSegment
    mov ah, [DisplayMode]
    cmp ah, 7
    je WideModeCharacters
    jmps SetEga
    nop

    ; In mode 7 a character is 9 dots wide, and some have shapes of their own for that.
    WideModeCharacters:
    mov bp, WideCharacters-EGA_BASE
    mov bx, $0E00                       ; 14 lines, block 0
    NextWide:
    push cs
    pop es
    es
    mov dx, [bp+0]                      ; the character, and its first line, which is empty
    or dx, dx
    je SetEga
    mov cx, 1
    inc bp
    call LoadCharacters
    add bp, 14
    jmps NextWide

    ; The registers, the memory and the picture.
    SetEga:
    call SetRegisters
    call ClearMemory
    call ShowPictureAgain
    call SetDataSegment
    cmp byte [DisplayMode], $0F
    jb HaveFont
    mov word [FontVector], TallFont-EGA_BASE

    ; A program may have a font of its own: for text its table is the third that <SaveTable> has, and for graphics the
    ; fourth.
    HaveFont:
    cmp byte [DisplayMode], 7
    ja GraphicsFont
    je TextFont
    cmp byte [DisplayMode], 3
    jbe TextFont
    GraphicsFont:
    les bx, [SaveTable]
    add bx, 12
    es
    les bx, [bx]
    mov ax, es
    or ax, bx
    je EndOfGraphicsFont
    mov si, 7                           ; the modes that it is for start at byte 7
    NextGraphicsMode:
    es
    mov al, [bx+si]
    cmp al, $FF                         ; the end
    je FontsDone
    cmp al, [DisplayMode]
    je TakeGraphicsFont
    inc si
    jmps NextGraphicsMode

    ; The rows, the height and the address.
    TakeGraphicsFont:
    cli
    es
    mov al, [bx]
    dec al
    mov [LastRow], al
    es
    mov ax, [bx+1]
    mov [CharacterHeight], ax
    es
    mov ax, [bx+3]
    mov [FontVector], ax
    es
    mov ax, [bx+5]
    mov [FontVector+2], ax
    sti
    EndOfGraphicsFont:
    jmps FontsDone
    TextFont:
    les bx, [SaveTable]
    add bx, 8
    es
    les bx, [bx]
    mov ax, es
    or ax, bx
    je FontsDone
    mov si, $000B                       ; the modes that it is for start at byte 11
    NextTextMode:
    es
    mov al, [bx+si]
    cmp al, $FF                         ; the end
    je FontsDone
    cmp al, [DisplayMode]
    je TakeTextFont
    inc si
    jmps NextTextMode

    ; The table is as function $11 needs the font, but BX has the height and the block the other way round in memory.
    TakeTextFont:
    es
    mov ah, [bx]
    es
    mov al, [bx+1]
    es
    mov cx, [bx+2]
    es
    mov dx, [bx+4]
    es
    mov bp, [bx+6]
    es
    mov es, [bx+8]
    push bx
    mov bx, ax
    mov ax, $1110
    int $10
    pop bx

    ; The rows. This should read the table, but ES is now the font's segment, so it takes the byte at the same offset
    ; there.
    es
    mov al, [bx+10]
    cmp al, $FF
    je FontsDone
    dec al
    mov [LastRow], al

    ; In the modes that a CGA or an MDA has too, their registers' values are kept as if there were one.
    FontsDone:
    call SetDataSegment
    cmp byte [DisplayMode], 7
    ja SetCursor
    mov bx, ModeRegisters-EGA_BASE
    mov al, [DisplayMode]
    sub ah, ah
    add bx, ax
    cs
    mov al, [bx]
    mov [ModeRegister], al
    mov al, $30
    cmp byte [DisplayMode], 6
    jne HaveColors
    mov al, $3F
    HaveColors:
    mov [ColorRegister], al

    ; On to the cursor's shape, which ends the service.
    SetCursor:
    mov cx, [CursorShape]
    jmps SetCursorShape
    nop
    ; Falls into <ModeRegisters>.
.endproc

;; What a CGA's mode register has in modes 0 to 6, and an MDA's in mode 7.
;; Also: COMPAT_MODE (EGATR84)
ModeRegisters:
    .byte $2C, $28, $2D, $29, $2A, $2E, $1E, $29

;; Changes the cursor's last line to what the EGA needs, which is the line after it, or 0 when the cursor goes to the
;; character's last line.
;; In: CH = the first line, CL = the last one
;; Out: CL = where the cursor ends
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
;; Also: CALC_CURSOR (EGATR84)
.proc FindCursorEnd
    cmp ch, 0
    jne NotFromTop
    inc cl
    jmps HaveEnd
    NotFromTop:
    inc cl
    cmp cl, [CharacterHeight]
    jb HaveEnd
    sub cl, cl

    ; An end 16 lines after the start goes one further.
    HaveEnd:
    push cx
    sub cl, ch
    cmp cl, $10
    pop cx
    jne Done
    inc cl
    Done:
    ret
.endproc
