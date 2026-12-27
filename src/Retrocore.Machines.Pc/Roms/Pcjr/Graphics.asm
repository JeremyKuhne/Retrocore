; retrocore: style=strict

;; Scrolling and characters in the graphics modes.

;; <ScrollUp> in the graphics modes.
;; In: AL = the number of lines, or 0 to clear the window, CX = its top left corner, DX = its bottom right one, BH = the
;; byte to clear with
;; Also: GRAPHICS_UP (PCJR83)
.proc ScrollGraphicsUp
    mov bl, al
    mov ax, cx
    call FindGraphicsCharacter
    mov di, ax
    sub dx, cx
    add dx, $0101
    shl dh, 1
    shl dh, 1
    cmp byte [DisplayMode], 6
    je HaveSize

    ; Two bytes for a character with 2 bits for a dot, and four with 4 bits. Mode $0A has 8 dots in two bytes, and mode
    ; 9, the other one with 32K, has four.
    shl dl, 1
    shl di, 1
    cmp byte [DisplayMode], 4
    je HaveSize
    cmp byte [DisplayMode], 5
    je HaveSize
    cmp byte [DisplayMode], $0A
    je HaveSize
    shl dl, 1
    shl di, 1
    HaveSize:
    push es
    pop ds
    sub ch, ch
    shl bl, 1
    shl bl, 1
    jz ClearWindow
    mov al, bl
    mov ah, 80
    mul ah
    mov si, di
    add si, ax
    mov ah, dh
    sub ah, bl
    NextRows:
    call MoveRows

    ; The modes with 32K have four sets of lines, 8K apart.
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], 9
    pop ds
    jc NextFields
    add si, $2000
    add di, $2000
    call MoveRows
    sub si, $3FB0
    sub di, $3FB0
    dec ah
    NextFields:
    sub si, $1FB0
    sub di, $1FB0
    dec ah
    jnz NextRows
    FillRows:
    mov al, bh
    NextClear:
    call ClearRows
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], 9
    pop ds
    jc ClearedFields
    add di, $2000
    call ClearRows
    sub di, $3FB0
    dec bl
    ClearedFields:
    sub di, $1FB0
    dec bl
    jnz NextClear
    jmp ReturnFromDisplay
    ClearWindow:
    mov bl, dh
    jmps FillRows
.endproc

;; <ScrollDown> in the graphics modes.
;; Inherit: <ScrollGraphicsUp> In
;; Also: GRAPHICS_DOWN (PCJR83)
.proc ScrollGraphicsDown
    std
    mov bl, al
    mov ax, dx
    call FindGraphicsCharacter
    mov di, ax
    sub dx, cx
    add dx, $0101
    shl dh, 1
    shl dh, 1
    cmp byte [DisplayMode], 6
    jz HaveSize
    shl dl, 1
    shl di, 1
    inc di
    cmp byte [DisplayMode], 4
    jz HaveSize
    cmp byte [DisplayMode], 5
    jz HaveSize
    cmp byte [DisplayMode], $0A
    jz HaveSize
    dec di
    shl dl, 1
    shl di, 1
    add di, 3
    HaveSize:
    sub ch, ch
    mov ax, 240                         ; three pairs of lines down, the character's last
    cmp byte [DisplayMode], 9
    jc HaveLast
    mov ax, 160                         ; one set of four, for the modes with 32K
    HaveLast:
    add di, ax
    shl bl, 1
    shl bl, 1
    jz ClearWindow
    mov al, bl
    mov ah, 80
    mul ah
    mov si, di
    sub si, ax
    mov ah, dh
    sub ah, bl
    push es
    pop ds
    NextRows:
    call MoveRows
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], 9
    pop ds
    jc NextFields
    add si, $2000
    add di, $2000
    call MoveRows
    sub si, $4050
    sub di, $4050
    dec ah
    NextFields:
    sub si, $2050
    sub di, $2050
    dec ah
    jnz NextRows
    FillRows:
    mov al, bh
    NextClear:
    call ClearRows
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], 9
    pop ds
    jc ClearedFields
    add di, $2000
    call ClearRows
    sub di, $4050
    dec bl
    ClearedFields:
    sub di, $2050
    dec bl
    jnz NextClear
    cld
    jmp ReturnFromDisplay
    ClearWindow:
    mov bl, dh
    jmps FillRows
.endproc

;; Moves a pair of dot rows, an even and an odd one.
;; In: DS:SI = the even one, ES:DI = where it goes, DL = the bytes in a row, CH = 0
;; Out: SI = where the odd one is, DI = where it went
;; Keeps: AX, BX, DX
;; Also: C95 (PCJR83)
.proc MoveRows
    mov cl, dl
    push si
    push di
    rep
    movsb
    pop di
    pop si
    add si, $2000
    add di, $2000
    push si
    push di
    mov cl, dl
    rep
    movsb
    pop di
    pop si
    ret
.endproc

;; Fills a pair of dot rows, an even and an odd one.
;; In: ES:DI = the even one, AL = the byte, DL = the bytes in a row, CH = 0
;; Out: DI = the odd one
;; Keeps: AX, BX, DX, SI
;; Also: C96 (PCJR83)
.proc ClearRows
    mov cl, dl
    push di
    rep
    stosb
    pop di
    add di, $2000
    push di
    mov cl, dl
    rep
    stosb
    pop di
    ret
.endproc

;; Draws a character at page 0's cursor in the graphics modes, once or more in a row.
;; In: AL = the character, BL = its color, and bit 7 to combine it with what is there by an exclusive or, CX = how many
;; Also: GRAPHICS_WRITE (PCJR83)
.proc WriteGraphicsCharacter
    xor ah, ah
    push ax
    call FindGraphicsCursor
    mov di, ax
    pop ax
    mov si, LowFontVector               ; the font's first half
    cmp al, $80
    jb HaveFont
    mov si, FontVector                  ; its second half
    sub al, $80
    HaveFont:
    push ds
    xor dx, dx
    mov ds, dx
    lds si, [si]
    mov dx, ds
    pop ds
    push dx
    shl ax, 1
    shl ax, 1
    shl ax, 1
    add si, ax
    cmp byte [DisplayMode], 4
    je Medium
    cmp byte [DisplayMode], 5
    je Medium
    cmp byte [DisplayMode], $0A
    jne NotMedium
    jmp FourColors
    NotMedium:
    cmp byte [DisplayMode], 6
    jne Low
    pop ds
    NextWide:
    push di
    push si
    mov dh, 4
    NextRows:
    lodsb
    test bl, $80
    jnz Combine
    stosb
    lodsb
    StoreOdd:
    es
    mov [di+$1FFF], al
    add di, 79
    dec dh
    jnz NextRows
    pop si
    pop di
    inc di
    loop NextWide
    Return:
    jmp ReturnFromDisplay
    Combine:
    es
    xor al, [di]
    stosb
    lodsb
    es
    xor al, [di+$1FFF]
    jmps StoreOdd
    Medium:
    pop ds
    mov dl, bl
    shl di, 1
    call ExpandColor
    NextMedium:
    push di
    push si
    mov dh, 4
    NextMediumRows:
    call WriteMediumRow
    add di, $2000
    call WriteMediumRow
    sub di, $1FB0
    dec dh
    jnz NextMediumRows
    pop si
    pop di
    inc di
    inc di
    loop NextMedium
    jmps Return
    Low:
    pop ds
    mov dl, bl
    shl di, 1
    shl di, 1
    call ExpandLowColor
    NextLow:
    push di
    push si
    mov dh, 4
    NextLowRows:
    call WriteLowRow
    add di, $2000
    call WriteLowRow
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], 9
    pop ds
    jne NextPair
    add di, $2000
    call WriteLowRow
    add di, $2000
    call WriteLowRow
    sub di, $3FB0
    dec dh
    NextPair:
    sub di, $1FB0
    dec dh
    jnz NextLowRows
    pop si
    pop di
    add di, 4
    loop NextLow
    jmps Return
    FourColors:
    pop ds
    mov dl, bl
    shl di, 1

    ; AH gets the color's low bit in all of its bits, and AL the high one.
    xor ax, ax
    test bl, 1
    jz HaveLowBit
    mov ah, $FF
    HaveLowBit:
    test bl, 2
    jz HaveHighBit
    mov al, $FF
    HaveHighBit:
    mov bx, ax
    NextFourColors:
    push di
    push si
    mov dh, 2
    NextFourRows:
    call WriteFourColorRow
    add di, $2000
    call WriteFourColorRow
    add di, $2000
    call WriteFourColorRow
    add di, $2000
    call WriteFourColorRow
    sub di, $5F60
    dec dh
    jnz NextFourRows
    pop si
    pop di
    inc di
    inc di
    loop NextFourColors
    jmp ReturnFromDisplay
.endproc

;; Draws a row of a character in mode $0A.
;; In: DS:SI = the row in the font, ES:DI = where it goes, BH = the color's low bit in all bits, BL = its high one, DL =
;; bit 7 to combine it with what is there by an exclusive or
;; Out: SI = the next row
;; Also: R21 (PCJR83)
.proc WriteFourColorRow
    lodsb
    mov ah, al
    and ax, bx
    test dl, $80
    jz Store
    es
    xor ah, [di]
    es
    xor al, [di+1]
    Store:
    es
    mov [di], ah
    es
    mov [di+1], al
    ret
.endproc

;; Function 8 in the graphics modes: finds the character that is drawn at page 0's cursor.
;; Out: AL = the character, or 0 when none looks like that
;; Also: GRAPHICS_READ (PCJR83)
.proc ReadGraphicsCharacter
    call FindGraphicsCursor
    mov si, ax
    sub sp, 8                           ; the character's eight rows
    mov bp, sp
    push es
    mov dh, 4
    cmp byte [DisplayMode], 6
    jz Wide
    cmp byte [DisplayMode], 4
    jz Medium
    cmp byte [DisplayMode], 5
    jz Medium
    cmp byte [DisplayMode], $0A
    jz Medium
    jmps Low
    Wide:
    pop ds
    NextWideRows:
    mov al, [si]
    mov [bp+0], al
    inc bp
    mov al, [si+$2000]
    mov [bp+0], al
    inc bp
    add si, 80
    dec dh
    jnz NextWideRows
    jmps Match
    Low:
    pop ds
    shl si, 1
    shl si, 1
    NextLowRows:
    call ReadLowRow
    add si, $2000
    call ReadLowRow
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], 9
    pop ds
    jne NextLowPair
    add si, $2000
    call ReadLowRow
    add si, $2000
    call ReadLowRow
    sub si, $3FB0
    dec dh
    NextLowPair:
    sub si, $1FB0
    dec dh
    jnz NextLowRows
    jmps Match
    Medium:
    pop ds
    shl si, 1
    NextRows:
    call ReadMediumRow
    add si, $2000
    call ReadMediumRow
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], $0A
    pop ds
    jne NextPair
    add si, $2000
    call ReadMediumRow
    add si, $2000
    call ReadMediumRow
    sub si, $3FB0
    dec dh
    NextPair:
    sub si, $1FB0
    dec dh
    jnz NextRows
    Match:
    xor ax, ax
    mov ds, ax
    les di, [LowFontVector]
    sub bp, 8
    mov si, bp
    cld
    xor al, al
    SearchFont:
    push ss
    pop ds
    mov dx, 128
    TryCharacter:
    push si
    push di
    mov cx, 8
    rep
    cmpsb
    pop di
    pop si
    jz Done
    inc al
    add di, 8
    dec dx
    jnz TryCharacter
    or al, al                           ; AL is 0 after both halves
    je Done
    sub ax, ax
    mov ds, ax
    les di, [FontVector]
    mov ax, es
    or ax, di                           ; is there a second half?
    jz Done
    mov al, 128
    jmps SearchFont
    Done:
    add sp, 8
    jmp ReturnFromDisplay
.endproc

;; Draws a row of a character with 2 bits for a dot.
;; In: DS:SI = the row in the font, ES:DI = where it goes, BX = the color in all dots, DL = bit 7 to combine it with
;; what is there by an exclusive or
;; Out: SI = the next row
;; Also: R35 (PCJR83)
.proc WriteMediumRow
    lodsb
    call DoubleBits
    ; Falls into <WriteDots>.
.endproc

;; Writes two bytes of dots in a color.
;; In: AX = a 1 in each bit of a dot that is set, ES:DI = where they go, BX = the color in all dots, DL = bit 7 to
;; combine them with what is there by an exclusive or
;; Also: R36 (PCJR83)
.proc WriteDots
    and ax, bx
    test dl, $80
    jz Store
    es
    xor ah, [di]
    es
    xor al, [di+1]
    Store:
    es
    mov [di], ah
    es
    mov [di+1], al
    ret
.endproc

;; Writes four dots of 4 bits.
;; In: AL = the dots, in bits 0 to 3, ES:DI = where they go, BX = the color in all dots, DL = bit 7 to combine them with
;; what is there by an exclusive or
;; Also: R38 (PCJR83)
.proc WriteLowDots
    call QuadrupleBits
    jmps WriteDots
.endproc

;; Draws a row of a character with 4 bits for a dot.
;; In: DS:SI = the row in the font, ES:DI = where it goes, BX = the color in all dots, DL = bit 7 to combine it with
;; what is there by an exclusive or
;; Out: SI = the next row
;; Keeps: BX, CX, DX, DI
;; Also: R39 (PCJR83)
.proc WriteLowRow
    lodsb
    push ax
    push cx
    mov cl, 4
    shr al, cl
    pop cx
    call WriteLowDots
    pop ax
    inc di
    inc di
    call WriteLowDots
    dec di
    dec di
    ret
.endproc

;; Fills BX with eight copies of a color of 2 bits.
;; In: BL = the color
;; Out: BX = the copies
;; Keeps: CX, DX
;; Also: R40 (PCJR83)
.proc ExpandColor
    and bl, 3
    mov al, bl
    push cx
    mov cx, 3
    NextCopy:
    shl al, 1
    shl al, 1
    or bl, al
    loop NextCopy
    mov bh, bl
    pop cx
    ret
.endproc

;; Fills BX with four copies of a color of 4 bits.
;; In: BL = the color
;; Out: BX = the copies
;; Keeps: AX, CX, DX
;; Also: R42 (PCJR83)
.proc ExpandLowColor
    push cx
    and bl, $0F
    mov bh, bl
    mov cl, 4
    shl bh, cl
    or bh, bl
    mov bl, bh
    pop cx
    ret
.endproc

;; Makes two bits of each bit.
;; In: AL = the bits, AH = 0
;; Out: AX = each of them twice
;; Keeps: BX, CX, DX
;; Also: R43 (PCJR83)
.proc DoubleBits
    push dx
    push cx
    push bx
    sub dx, dx
    mov cx, 1
    NextBit:
    mov bx, ax
    and bx, cx
    or dx, bx
    shl ax, 1
    shl cx, 1
    mov bx, ax
    and bx, cx
    or dx, bx
    shl cx, 1
    jnc NextBit
    mov ax, dx
    pop bx
    pop cx
    pop dx
    ret
.endproc

;; Makes four bits of each bit.
;; In: AL = the bits, in bits 0 to 3
;; Out: AX = each of them four times
;; Keeps: BX, CX, DX
;; Also: R45 (PCJR83)
.proc QuadrupleBits
    push dx
    xor dx, dx
    test al, 8
    jz Bit2
    or dh, $F0
    Bit2:
    test al, 4
    jz Bit1
    or dh, $0F
    Bit1:
    test al, 2
    jz Bit0
    or dl, $F0
    Bit0:
    test al, 1
    jz Done
    or dl, $0F
    Done:
    mov ax, dx
    pop dx
    ret
.endproc

;; Reads 8 dots of 2 bits: each that isn't the background is a 1.
;; In: DS:SI = the two bytes, SS:BP = where the byte with the dots goes
;; Out: BP = the place after it
;; Keeps: BX, SI, DI
;; Also: R50 (PCJR83)
.proc ReadMediumRow
    mov ah, [si]
    mov al, [si+1]
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], $0A
    pop ds
    jne HaveDots

    ; Mode $0A: puts the low bits and the high bits of the colors side by side, in the order of the other modes.
    push bx
    mov cx, 8
    NextPair:
    sar ah, 1
    rcr bx, 1
    sar al, 1
    rcr bx, 1
    loop NextPair
    mov ax, bx
    pop bx
    HaveDots:
    mov cx, $C000
    xor dl, dl
    NextDot:
    test cx, ax
    jz HaveDot
    stc
    HaveDot:
    rcl dl, 1
    shr cx, 1
    shr cx, 1
    jnc NextDot
    mov [bp+0], dl
    inc bp
    ret
.endproc

;; Reads 8 dots of 4 bits: each that isn't the background is a 1.
;; In: DS:SI = the four bytes, SS:BP = where the byte with the dots goes
;; Out: BP = the place after it
;; Keeps: BX, SI, DI
;; Also: R55 (PCJR83)
.proc ReadLowRow
    mov ah, [si]
    mov al, [si+1]
    xor dl, dl
    call ReadLowDots
    mov ah, [si+2]
    mov al, [si+3]
    call ReadLowDots
    mov [bp+0], dl
    inc bp
    ret
.endproc

;; Reads four dots of 4 bits.
;; In: AX = the dots, DL = the dots before
;; Out: DL = the same, with four more
;; Keeps: AX, BX, SI, DI, BP
;; Also: R56 (PCJR83)
.proc ReadLowDots
    mov cx, $F000
    NextDot:
    test cx, ax
    jz HaveDot
    stc
    HaveDot:
    rcl dl, 1
    shr cx, 1
    shr cx, 1
    shr cx, 1
    shr cx, 1
    jnc NextDot
    ret
.endproc

;; Out: AX = the offset of page 0's cursor in the graphics memory, half of it with two bytes for a character and a
;; quarter with four
;; Keeps: BX, CX, DX
;; Also: R59 (PCJR83)
.proc FindGraphicsCursor
    mov ax, [CursorPositions]
    ; Falls into <FindGraphicsCharacter>.
.endproc

;; In: AH = a row, AL = a column
;; Out: AX = its offset in the graphics memory, half of it with two bytes for a character and a quarter with four
;; Keeps: BX, CX, DX
;; Also: GRAPH_POSN (PCJR83)
.proc FindGraphicsCharacter
    push bx
    mov bx, ax
    mov al, ah
    mul byte [Columns]
    cmp byte [DisplayMode], 9
    jnc HaveLine
    shl ax, 1                           ; four lines of 80 bytes in each field, or two with 32K
    HaveLine:
    shl ax, 1
    sub bh, bh
    add ax, bx
    pop bx
    ret
.endproc
