; retrocore: style=strict

;; The colors of a CGA's modes, and reading and writing dots.

;; Interrupt $10, AH = 11: sets the background and the border as a CGA's color register would, or colors 1 to 3 in the
;; graphics modes. In a monochrome mode it does nothing, and for a CGA the PC's own services do it.
;; In: BH = 0 for the background and the border, else for the set; BL = the color, 0 to 31, or the set, 0 or 1
;; Also: AHB (EGATR84)
.proc SetColors
    cmp byte [CrtcPort], $B4
    je Done
    test byte [EgaState], MONOCHROME_MONITOR
    je OnEga
    int $42
    Done:
    jmp ReturnFromDisplay

    ; BP = 1 when a program wants a copy of the palette, and ES:DI is where.
    OnEga:
    sub ax, ax
    mov bp, ax
    les di, [SaveTable]
    add di, 4
    es
    les di, [di]
    mov ax, es
    or ax, di
    je HaveCopy
    inc bp
    HaveCopy:
    call ResetAttributes
    or bh, bh
    jne SetPalette

    ; The color goes to <ColorRegister>. CH = the register without bit 4.
    mov bh, bl
    mov al, [ColorRegister]
    and al, $E0
    and bl, $1F
    or al, bl
    mov [ColorRegister], al
    mov bl, bh
    and bh, 8
    shl bh, 1
    mov ch, al
    and ch, <~$10
    or ch, ch                           ; this does nothing

    ; A CGA's color has the intensity in bit 3, and the EGA's palette has it in bit 4.
    and bl, $0F
    mov bh, bl
    shl bl, 1
    and bl, $10
    and bh, 7
    or bl, bh

    ; In graphics modes the background is palette register 0.
    mov al, [DisplayMode]
    cmp al, 3
    jbe SetBorder
    mov ah, 0
    mov al, bl
    call WriteAttributeRegister
    or bp, bp
    je SetBorder
    es
    mov [di], bl

    ; The border, but not in the 350 lines of text.
    SetBorder:
    cmp byte [DisplayMode], 3
    ja WriteBorder
    call IsEnhanced
    jb CopyBorder
    WriteBorder:
    mov ah, OVERSCAN
    mov al, bl
    call WriteAttributeRegister
    CopyBorder:
    or bp, bp
    je KeepSet
    es
    mov [di+16], bl

    ; The set that is in <ColorRegister> now, to write the palette's colors 1 to 3 again.
    KeepSet:
    mov bl, ch
    and bl, $20
    mov cl, 5
    shr bl, cl

    ; In graphics modes, colors 1 to 3 are green, red and brown, or with set 1 cyan, magenta and white. Bit 4 of
    ; <ColorRegister> makes them bright.
    SetPalette:
    cmp byte [DisplayMode], 3
    jbe End
    mov al, [ColorRegister]
    and al, <~$20
    and bl, 1
    je HaveSet
    or al, $20
    HaveSet:
    mov [ColorRegister], al
    and al, $10
    or al, 2
    or bl, al
    mov ah, 1
    mov al, bl
    call WriteAttributeRegister
    or bp, bp
    je Color2
    es
    mov [di+1], bl
    Color2:
    inc bl
    inc bl
    mov ah, 2
    mov al, bl
    call WriteAttributeRegister
    or bp, bp
    je Color3
    es
    mov [di+2], bl
    Color3:
    inc bl
    inc bl
    mov ah, 3
    mov al, bl
    call WriteAttributeRegister
    or bp, bp
    je End
    es
    mov [di+3], bl
    End:
    call ShowPicture
    jmp ReturnFromDisplay
.endproc

;; Finds a dot in the EGA's own graphics modes.
;; In: AX = the line, CX = the column, BH = the page
;; Out: BX = the byte's offset, AL = the dot's bit, CL = its number from the left, CH = the column's high byte
;; Keeps: SI, DI, BP, DS, ES
;; Also: DOT_SUP_1 (EGATR84)
.proc FindDotInPlanes
    mul word [Columns]
    push cx
    shr cx, 1
    shr cx, 1
    shr cx, 1
    add ax, cx
    mov bl, bh
    sub bh, bh
    mov cx, bx
    mov bx, [PageLength]
    jcxz HavePage
    NextPage:
    add ax, bx
    loop NextPage
    HavePage:
    pop cx
    mov bx, ax
    and cl, 7
    mov al, $80
    shr al, cl
    ret
.endproc

;; Finds a dot in modes 4 to 6.
;; In: DX = the line, CX = the column, AL = a color
;; Out: SI = the byte's offset, AH = the dot's bits, CL = how far they are from the left, DH = the bits in a dot, AL =
;;     the color moved to the left end
;; Keeps: BX, DI, BP, DS, ES
;; Also: R3 (EGATR84)
.proc FindCgaDot
    push bx
    push ax

    ; 80 bytes for each pair of lines, and $2000 more for the odd one.
    mov al, $28
    push dx
    and dl, $FE
    mul dl
    pop dx
    test dl, 1
    je HaveLine
    add ax, $2000
    HaveLine:
    mov si, ax
    pop ax

    ; Modes 4 and 5: BH = two bits in a dot, BL = the leftmost dot's bits, CH = what a column's dot in its byte is, CL =
    ; the shift for a byte's column.
    mov dx, cx
    mov bx, 2*256+%11000000
    mov cx, 3*256+2
    cmp byte [DisplayMode], 6
    jb HaveMode

    ; Mode 6: one bit in a dot.
    mov bx, 1*256+%10000000
    mov cx, 7*256+3
    HaveMode:
    and ch, dl
    shr dx, cl
    add si, dx
    mov dh, bh
    sub cl, cl
    NextBit:
    ror al, 1
    add cl, ch
    dec bh
    jne NextBit
    mov ah, bl
    shr ah, cl
    pop bx
    ret
.endproc

;; Interrupt $10, AH = 12: writes a dot.
;; In: AL = the color, with bit 7 set for an exclusive or with what is there; DX = the line, CX = the column, BH = the
;;     page in the EGA's own modes
;; Also: AHC (EGATR84)
.proc WriteDot
    cmp byte [DisplayMode], 7
    ja WriteDotInPlanes

    ; Modes 4 to 6.
    push dx
    mov dx, $B800
    mov es, dx
    pop dx
    push ax
    push ax
    call FindCgaDot
    shr al, cl
    and al, ah
    es
    mov cl, [si]
    pop bx
    test bl, $80                        ; the color, as it was
    jne Combine
    not ah
    and cl, ah
    or al, cl
    Write:
    es
    mov [si], al
    pop ax
    jmp ReturnFromDisplay
    Combine:
    xor al, cl
    jmps Write
.endproc

;; Writes a dot in the EGA's own graphics modes. It ends <WriteDot>.
;; In: AL = the color, with bit 7 set for an exclusive or; DX = the line, CX = the column, BH = the page
;; Also: WRITE_DOT_2 (EGATR84)
.proc WriteDotInPlanes
    cmp byte [DisplayMode], $0F
    jb HaveColor
    call HasLargeMemory
    jb HaveColor

    ; Modes 15 and 16 with 64K have only bits 0 and 2 of a color. Each goes to both planes of its pair.
    and al, $85
    mov ah, al
    shl ah, 1
    or al, ah

    ; Only the dot's bit is written.
    HaveColor:
    push ax
    mov ax, dx
    call FindDotInPlanes
    mov dh, EGA_PORTS
    mov dl, <GraphicsController
    mov ah, BIT_MASK
    call OutIndexed
    push dx
    mov dx, PLANES_SEGMENT
    mov es, dx
    pop dx
    pop ax
    mov ch, al
    test ch, $80
    je Replace
    mov ah, WRITE_FUNCTION
    mov al, XOR_WITH_MEMORY
    call OutIndexed
    jmps WriteColor
    nop

    ; The dot gets color 0 first.
    Replace:
    mov dl, <Sequencer
    mov ah, MAP_MASK
    mov al, $FF
    call OutIndexed
    es
    mov al, [bx]                        ; the graphics controllers take the other dots
    sub al, al
    es
    mov [bx], al

    ; The dot in the color's planes.
    WriteColor:
    mov dl, <Sequencer
    mov ah, MAP_MASK
    mov al, ch
    and al, $0F
    call OutIndexed
    es
    mov al, [bx]
    mov al, $FF
    es
    mov [bx], al

    ; All planes, no exclusive or, and all bits again. AH is still <MAP_MASK>.
    call OutIndexed
    mov dl, <GraphicsController
    mov ah, WRITE_FUNCTION
    sub al, al
    call OutIndexed
    mov ah, BIT_MASK
    mov al, $FF
    call OutIndexed
    jmp ReturnFromDisplay
.endproc

;; Finds a dot in the planes, to read it with <ReadPlaneDot>.
;; In: DX = the line, CX = the column, BH = the page
;; Out: ES:BX = the byte, CH = how far the dot is from the right, AL = 0, DX = 0
;; Keeps: SI, DI, BP, DS
;; Also: RD_S (EGATR84)
.proc StartReadDot
    push ax
    push dx
    mov dx, PLANES_SEGMENT
    mov es, dx
    pop dx
    pop ax
    mov ax, dx
    call FindDotInPlanes
    mov ch, 7
    sub ch, cl
    sub dx, dx
    mov al, 0
    ret
.endproc

;; Reads a dot from one plane.
;; In: AL = the plane, ES:BX = the byte, CH = how far the dot is from the right
;; Out: AH = the bit
;; Keeps: AL, BX, DX, SI, DI, BP, DS, ES
;; Also: RD_1S (EGATR84)
.proc ReadPlaneDot
    mov cl, ch
    mov ah, READ_PLANE
    push dx
    mov dh, EGA_PORTS
    mov dl, <GraphicsController
    call OutIndexed
    pop dx
    es
    mov ah, [bx]
    shr ah, cl
    and ah, 1
    ret
.endproc

;; Interrupt $10, AH = 13: reads a dot.
;; In: DX = the line, CX = the column, BH = the page in the EGA's own modes
;; Out: AL = the color
;; Also: AHD (EGATR84)
.proc ReadDot
    cmp byte [DisplayMode], 7
    ja ReadDotInPlanes

    ; Modes 4 to 6.
    push dx
    mov dx, $B800
    mov es, dx
    pop dx
    call FindCgaDot
    es
    mov al, [si]
    and al, ah
    shl al, cl
    mov cl, dh
    rol al, cl
    jmp ReturnFromDisplay
.endproc

;; Reads a dot in the EGA's own graphics modes. It ends <ReadDot>.
;; In: DX = the line, CX = the column, BH = the page
;; Out: AL = the color
.proc ReadDotInPlanes
    cmp byte [DisplayMode], $0F
    jb FourPlanes
    call HasLargeMemory
    jb FourPlanes

    ; Modes 15 and 16 with 64K: a pair of planes is a bit of the color, and gives both bits of its pair.
    call StartReadDot
    call ReadPlaneDot
    or dl, ah
    shl ah, 1
    or dl, ah
    mov al, 2
    call ReadPlaneDot
    shl ah, 1
    shl ah, 1
    or dl, ah
    shl ah, 1
    or dl, ah
    mov al, dl
    jmp ReturnFromDisplay
    FourPlanes:
    call StartReadDot
    NextPlane:
    call ReadPlaneDot
    mov cl, al
    shl ah, cl
    or dl, ah
    inc al
    cmp al, 3
    jbe NextPlane
    mov al, dl
    jmp ReturnFromDisplay
.endproc
