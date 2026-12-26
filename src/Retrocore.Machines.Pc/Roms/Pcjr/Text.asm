; retrocore: style=strict

;; The display's modes, characters and dots.

;; The values of the 6845's 16 registers: for the modes with 40 columns, for those with 80, for the graphics modes with
;; 16K, and for the ones with 32K. <ModeTableVector> has this table unless a program changes it.
;; Also: VIDEO_PARMS (JRTR83)
ModeTables:
    .byte $38, $28, $2C, $06, $1F, 6, $19
    .byte $1C, 2, 7, 6, 7
    .byte 0, 0, 0, 0
    .byte $71, $50, $5A, $0C, $1F, 6, $19
    .byte $1C, 2, 7, 6, 7
    .byte 0, 0, 0, 0
    .byte $38, $28, $2B, $06, $7F, 6, $64
    .byte $70, 2, 1, $26, 7
    .byte 0, 0, 0, 0
    .byte $71, $50, $56, $0C, $3F, 6, $32
    .byte $38, 2, 3, $26, 7
    .byte 0, 0, 0, 0

;; Function 8: reads the character at a page's cursor.
;; In: AH = the mode, BH = the page
;; Out: AL = the character at the cursor, AH = its attribute, in text
;; Also: READ_AC_CURRENT (JRTR83)
.proc ReadCharacter
    cmp ah, 4
    jc Text
    jmp ReadGraphicsCharacter
    Text:
    call FindCursor
    mov si, bx
    push es
    pop ds
    lodsw
    jmp ReturnFromDisplay
.endproc

;; In: BH = the page
;; Out: BX = the offset of its cursor in the display's memory, CX = 0
;; Also: FIND_POSITION (JRTR83)
.proc FindCursor
    mov cl, bh
    xor ch, ch
    mov si, cx
    shl si, 1
    mov ax, [si+CursorPositions]
    xor bx, bx
    jcxz HavePage
    NextPage:
    add bx, [PageLength]
    loop NextPage
    HavePage:
    call FindCharacter
    add bx, ax
    ret
.endproc

;; Function 9: writes characters with their attribute.
;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;; write, from the cursor on
;; Also: WRITE_AC_CURRENT (JRTR83)
.proc WriteWithAttribute
    cmp ah, 4
    jc Text
    jmp WriteGraphicsCharacter
    Text:
    mov ah, bl
    push ax
    push cx
    call FindCursor
    mov di, bx
    pop cx
    pop ax
    NextCharacter:
    stosw
    loop NextCharacter
    jmp ReturnFromDisplay
.endproc

;; Function 10: writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;; cursor on
;; Also: WRITE_C_CURRENT (JRTR83)
.proc WriteCharacter
    cmp ah, 4
    jc Text
    jmp WriteGraphicsCharacter
    Text:
    push ax
    push cx
    call FindCursor
    mov di, bx
    pop cx
    pop bx
    NextCharacter:
    mov al, bl
    stosb
    inc di
    loop NextCharacter
    jmp ReturnFromDisplay
.endproc

;; Function 13: reads a dot.
;; In: DX = the row, CX = the column
;; Out: AL = the dot's color
;; Also: READ_DOT (JRTR83)
.proc ReadDot
    cmp byte [DisplayMode], $0A
    je FourColors
    call FindDot
    es
    mov al, [si]
    and al, ah
    shl al, cl
    mov cl, dh
    rol al, cl
    jmp ReturnFromDisplay

    ; Mode $0A has the color's low bits in the even bytes and the high bits in the odd ones, at the same places.
    ;; Also: READ_ODD (JRTR83)
    FourColors:
    call FindDot
    push dx
    push cx
    push ax
    es
    mov al, [si+1]
    and al, ah
    shl al, cl
    mov cl, dh
    inc cl
    rol al, cl
    mov bx, ax
    pop ax
    pop cx
    pop dx
    es
    mov al, [si]
    and al, ah
    shl al, cl
    mov cl, dh
    rol al, cl
    or al, bl
    jmp ReturnFromDisplay
.endproc

;; Function 12: writes a dot.
;; In: DX = the row, CX = the column, AL = the color, and bit 7 to combine it with what is there by an exclusive or
;; Also: WRITE_DOT (JRTR83)
.proc WriteDot
    push cx
    push dx
    push ax
    push ax
    call FindDot
    shr al, cl
    and al, ah
    es
    mov cl, [si]
    pop bx
    test bl, $80
    jnz Combine
    not ah
    and cl, ah
    or al, cl
    Store:
    es
    mov [si], al
    pop ax
    pop dx
    pop cx
    cmp byte [DisplayMode], $0A
    jne Return

    ; Mode $0A: the color's high bit goes into the byte after.
    push ax
    push ax
    shr al, 1
    call FindDot
    shr al, cl
    and al, ah
    es
    mov cl, [si+1]
    pop bx
    test bl, $80
    jnz CombineHighBit
    not ah
    and cl, ah
    or al, cl
    StoreHighBit:
    es
    mov [si+1], al
    pop ax
    Return:
    jmp ReturnFromDisplay
    Combine:
    xor al, cl
    jmps Store
    CombineHighBit:
    xor al, cl
    jmps StoreHighBit
.endproc

;; In: DX = the row, CX = the column, AL = a color
;; Out: SI = the dot's offset, AH = the mask of its bits, CL = how far they are from the top, DH = how many there are,
;; AL = the color at the top
;; Keeps: BX
;; Also: C72 (JRTR83)
.proc FindDot
    push bx
    push ax
    mov al, 40                          ; half of the 80 bytes in a pair of lines
    push dx
    and dl, $FE
    cmp byte [DisplayMode], 9
    jc HaveRow
    and dl, $FC
    HaveRow:
    mul dl
    pop dx
    test dl, 1
    jz HaveField
    add ax, $2000
    HaveField:
    cmp byte [DisplayMode], 9
    jc HaveLine
    test dl, 2
    jz HaveLine
    add ax, $4000
    HaveLine:
    mov si, ax
    pop ax
    mov dx, cx

    ; BH = the bits of a dot, BL = the mask at the top, CH = the column's bits within a byte, CL = how many they are.
    mov bx, $02C0
    mov cx, $0302
    cmp byte [DisplayMode], 4
    je HaveScale
    cmp byte [DisplayMode], 5
    je HaveScale
    mov bx, $04F0
    mov cx, $0101
    cmp byte [DisplayMode], $0A
    je HighResolution
    cmp byte [DisplayMode], 6
    jne HaveScale
    HighResolution:
    mov bx, $0180
    mov cx, $0703
    HaveScale:
    and ch, dl
    shr dx, cl
    add si, dx
    cmp byte [DisplayMode], $0A
    jne HaveByte
    add si, dx                          ; a pair of bytes for 8 dots
    HaveByte:
    mov dh, bh
    sub cl, cl
    NextBit:
    ror al, 1
    add cl, ch
    dec bh
    jnz NextBit
    mov ah, bl
    shr ah, cl
    pop bx
    ret
.endproc
