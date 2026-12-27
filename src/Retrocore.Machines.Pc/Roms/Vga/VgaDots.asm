; retrocore: style=strict

;; Interrupt $10's AH = 12 and 13: writing and reading a dot.

;; Interrupt $10, AH = 12: writes a dot.
;; In: AL = the color, whose bit 7 asks for an exclusive or with what is there, but not in mode 19; DX = the line, CX =
;;     the column, BH = the page in modes 13 to 18
.proc WriteDot
    mov ah, [DisplayMode]

    ; AH's bits, twice: SI = the mode * 2.
    mov si, ax
    push cx
    mov cl, 8
    shr si, cl
    pop cx
    shl si, 1
    cs
    mov si, [si+MemoryKinds-VGA_BASE]
    shl si, 1
    cmp si, 5*2
    jae Done
    cs
    jmp word [si+WritesDot-VGA_BASE]
    Done:
    jmp ReturnFromDisplay
.endproc

;; What writes a dot, by the kind of memory.
WritesDot:
    .word ReturnFromDisplay-VGA_BASE, ReturnFromDisplay-VGA_BASE
    .word WriteCgaDot-VGA_BASE
    .word WriteDotInPlanes-VGA_BASE
    .word WriteDotInBytes-VGA_BASE

;; Writes a dot in modes 4 to 6.
;; In: AL = the color, with bit 7 set for an exclusive or; DX = the line, CX = the column, DS = 0
.proc WriteCgaDot
    cs
    mov es, [ColorSegmentWord-VGA_BASE]
    push ax                             ; once for the color's bit 7, and once for the caller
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

;; Writes a dot in the modes with four planes.
;; In: AL = the color, with bit 7 set for an exclusive or; DX = the line, CX = the column, BH = the page, DS = 0
.proc WriteDotInPlanes
    push ax
    mov ax, dx
    call FindDotInPlanes
    mov dx, GraphicsController
    mov ah, al
    mov al, BIT_MASK
    out dx, ax
    cs
    mov es, [PlanesSegmentWord-VGA_BASE]
    pop ax
    mov ch, al
    test ch, $80
    je Replace
    mov ax, XOR_WITH_MEMORY*256+WRITE_FUNCTION
    out dx, ax
    jmps WriteColor

    ; The dot becomes 0 in all planes.
    Replace:
    mov dl, <Sequencer
    mov ax, $FF*256+MAP_MASK
    out dx, ax
    es
    mov al, [bx]                        ; the graphics controller takes the other dots
    sub al, al
    es
    mov [bx], al

    ; The dot in the color's planes.
    WriteColor:
    mov dl, <Sequencer
    mov al, MAP_MASK
    mov ah, ch
    and ah, $0F
    out dx, ax
    es
    mov ah, [bx]                        ; the graphics controller takes what is there
    mov ah, $FF
    es
    mov [bx], ah
    out dx, ax                          ; AL still is <MAP_MASK>: all planes again
    mov dl, <GraphicsController
    mov ax, WRITE_FUNCTION
    out dx, ax
    mov ax, $FF*256+BIT_MASK
    out dx, ax
    xchg ah, al
    jmp ReturnFromDisplay
.endproc

;; Writes a dot in mode 19.
;; In: AL = the color, DX = the line, CX = the column
.proc WriteDotInBytes
    push ax
    mov ax, dx
    mov bx, 320
    mul bx
    add ax, cx
    mov si, ax
    pop ax
    cs
    mov es, [PlanesSegmentWord-VGA_BASE]
    es
    mov [si], al
    jmp ReturnFromDisplay
.endproc

;; Interrupt $10, AH = 13: reads a dot.
;; In: DX = the line, CX = the column, BH = the page in modes 13 to 18
;; Out: AL = the color
.proc ReadDot
    mov ah, [DisplayMode]

    ; AH's bits, twice: SI = the mode * 2.
    mov si, ax
    push cx
    mov cl, 8
    shr si, cl
    pop cx
    shl si, 1
    cs
    mov si, [si+MemoryKinds-VGA_BASE]
    shl si, 1
    cmp si, 5*2
    jae Done
    cs
    jmp word [si+ReadsDot-VGA_BASE]
    Done:
    jmp ReturnFromDisplay
.endproc

;; What reads a dot, by the kind of memory.
ReadsDot:
    .word ReturnFromDisplay-VGA_BASE, ReturnFromDisplay-VGA_BASE
    .word ReadCgaDot-VGA_BASE
    .word ReadDotInPlanes-VGA_BASE
    .word ReadDotInBytes-VGA_BASE

;; Reads a dot in modes 4 to 6.
;; In: DX = the line, CX = the column, DS = 0
;; Out: AL = the color
.proc ReadCgaDot
    cs
    mov es, [ColorSegmentWord-VGA_BASE]
    call FindCgaDot
    es
    mov al, [si]
    and al, ah
    shl al, cl
    mov cl, dh
    rol al, cl
    jmp ReturnFromDisplay
.endproc

;; Reads a dot in the modes with four planes.
;; In: DX = the line, CX = the column, BH = the page, DS = 0
;; Out: AL = the color
.proc ReadDotInPlanes
    cs
    mov es, [PlanesSegmentWord-VGA_BASE]
    mov ax, dx
    call FindDotInPlanes

    ; CH = how far the dot is from the right, AH = the plane, DL = the color.
    mov ch, 7
    sub ch, cl
    sub dx, dx
    mov ah, 0
    NextPlane:
    mov cl, ch
    mov al, READ_PLANE
    push dx
    mov dx, GraphicsController
    out dx, ax
    pop dx
    es
    mov al, [bx]
    shr al, cl
    and al, 1
    mov cl, ah
    shl al, cl
    or dl, al
    inc ah
    cmp ah, 3
    jbe NextPlane
    mov al, dl
    jmp ReturnFromDisplay
.endproc

;; Reads a dot in mode 19.
;; In: DX = the line, CX = the column
;; Out: AL = the color
.proc ReadDotInBytes
    push ax
    mov ax, dx
    mov bx, 320
    mul bx
    add ax, cx
    mov di, ax
    pop ax
    cs
    mov es, [PlanesSegmentWord-VGA_BASE]
    es
    mov al, [di]
    jmp ReturnFromDisplay
.endproc

;; Finds a dot in modes 4 to 6.
;; In: DX = the line, CX = the column, AL = a color
;; Out: SI = the byte's offset, AH = the dot's bits, CL = how far they are from the left, DH = the bits in a dot, AL =
;;     the color moved to the left end
;; Keeps: BX, DI, BP, DS, ES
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

    ; Modes 4 and 5: BH = two bits in a dot, BL = the leftmost dot's bits, CH = the column's bits that
    ; say which dot of its byte it is, CL = how many they are.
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

;; Finds a dot in the modes with four planes.
;; In: AX = the line, CX = the column, BH = the page, DS = 0
;; Out: BX = the byte's offset, AL = the dot's bit, CL = its number from the left, CH = the column's high byte
;; Keeps: SI, DI, BP, DS, ES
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
