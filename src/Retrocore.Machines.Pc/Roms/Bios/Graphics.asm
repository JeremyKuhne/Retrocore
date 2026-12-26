; retrocore: style=strict

;; Scrolling and characters in the graphics modes.

;; <ScrollUp> in the graphics modes.
;; In: AL = the number of lines, or 0 to clear the window, CX = its top left corner, DX = its bottom right one, BH = the
;;     byte to clear with
;; Also: GRAPHICS_UP (PCTR83)
.proc ScrollGraphicsUp
    mov bl, al
    mov ax, cx
    call FindGraphicsCharacter
    mov di, ax
    sub dx, cx
    add dx, $0101

    ; DH counts pairs of dot rows, an even and an odd one, four for each line. DL counts bytes.
    shl dh, 1
    shl dh, 1
    cmp byte [DisplayMode], 6
    jnc HaveSize
    shl dl, 1                           ; 320 dots: two bytes for a character
    shl di, 1
    HaveSize:
    push es
    pop ds
    sub ch, ch
    shl bl, 1
    shl bl, 1
    jz ClearWindow
    mov al, bl
    mov ah, 80                          ; the bytes in a dot row
    mul ah
    mov si, di
    add si, ax
    mov ah, dh
    sub ah, bl
    NextRows:
    call MoveRows
    sub si, $1FB0                       ; the next pair
    sub di, $1FB0
    dec ah
    jnz NextRows
    FillRows:
    mov al, bh
    NextClear:
    call ClearRows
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
;; Also: GRAPHICS_DOWN (PCTR83)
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
    jnc HaveSize
    shl dl, 1
    shl di, 1
    inc di                              ; the character's second byte
    HaveSize:
    push es
    pop ds
    sub ch, ch
    add di, 240                         ; to the line's last pair of dot rows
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
    NextRows:
    call MoveRows
    sub si, $2050
    sub di, $2050
    dec ah
    jnz NextRows
    FillRows:
    mov al, bh
    NextClear:
    call ClearRows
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
;; Out: SI = the odd one, DI = where that went, CX = 0
;; Also: R17 (PCTR83)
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
;; Out: DI = the odd one, CX = 0
;; Also: R18 (PCTR83)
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
;; Also: GRAPHICS_WRITE (PCTR83)
.proc WriteGraphicsCharacter
    mov ah, 0
    push ax
    call FindGraphicsCursor
    mov di, ax
    pop ax
    cmp al, $80
    jae UpperHalf
.if VERSION >= 2
    mov si, Font-ROM_BASE
.else
    mov si, $FA6E
.endif
    push cs
    jmps HaveFont

    ; Characters 128 to 255 are where <FontVector> says.
    UpperHalf:
    sub al, $80
    push ds
    sub si, si
    mov ds, si
    lds si, [FontVector]
    mov dx, ds
    pop ds
    push dx
    HaveFont:
    shl ax, 1                           ; eight bytes for each
    shl ax, 1
    shl ax, 1
    add si, ax
    cmp byte [DisplayMode], 6
    pop ds
    jc Medium

    ; Mode 6: a byte of the font is eight dots.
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
    add di, 79                          ; STOSB went one on
    dec dh
    jnz NextRows
    pop si
    pop di
    inc di
    loop NextWide
    jmp ReturnFromDisplay
    Combine:
    es
    xor al, [di]
    stosb
    lodsb
    es
    xor al, [di+$1FFF]
    jmps StoreOdd

    ; Modes 4 and 5: a byte of the font makes two bytes. The colors are 0 and BL's.
    Medium:
    mov dl, bl
    shl di, 1                           ; two bytes for a character
    call ExpandColor
    NextCharacter:
    push di
    push si
    mov dh, 4
    NextMediumRows:
    lodsb
    call DoubleBits
    and ax, bx                          ; BL's color where the font has a 1
    test dl, $80
    jz StoreEven
    es
    xor ah, [di]
    es
    xor al, [di+1]
    StoreEven:
    es
    mov [di], ah
    es
    mov [di+1], al
    lodsb
    call DoubleBits
    and ax, bx
    test dl, $80
    jz StoreMediumOdd
    es
    xor ah, [di+$2000]
    es
    xor al, [di+$2001]
    StoreMediumOdd:
    es
    mov [di+$2000], ah
    es
    mov [di+$2001], al
    add di, 80
    dec dh
    jnz NextMediumRows
    pop si
    pop di
.if VERSION = 3
    inc di
    inc di
.else
    add di, 2
.endif
    loop NextCharacter
    jmp ReturnFromDisplay
.endproc

;; Finds the character that is drawn at page 0's cursor in the graphics modes.
;; Out: AL = the character, or 0 when none looks like that
;; Also: GRAPHICS_READ (PCTR83)
.proc ReadGraphicsCharacter
    call FindGraphicsCursor
    mov si, ax
    sub sp, 8                           ; for the character's eight bytes
    mov bp, sp
    cmp byte [DisplayMode], 6
    push es
    pop ds
    jc Medium
    mov dh, 4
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
    nop                                 ; two bytes for a character
    Medium:
    shl si, 1
    mov dh, 4
    NextRows:
    call ReadMediumRow
    add si, $2000
    call ReadMediumRow
    sub si, $1FB0
    dec dh
    jnz NextRows
    Match:
.if VERSION >= 2
    mov di, Font-ROM_BASE
.endif
.if VERSION = 3
    nop
.endif
.if VERSION = 1
    mov di, $FA6E
.endif
    push cs
    pop es
    sub bp, 8                           ; back to the first of the eight
    mov si, bp
    cld
    mov al, 0
    SearchFont:
    push ss
    pop ds
    mov dx, 128

    ; Compare the eight bytes with each character of the font.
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
    cmp al, 0
    je Done                             ; all 256 were tried
    sub ax, ax
    mov ds, ax
    les di, [FontVector]                ; where <FontVector> says, if it is set
    mov ax, es
    or ax, di
    jz Done
    mov al, 128
    jmps SearchFont
    Done:
    add sp, 8
    jmp ReturnFromDisplay
.endproc

;; In: BL = a color, 0 to 3
;; Out: BX = the color for eight dots
;; Keeps: CX
;; Also: S19 (PCTR83)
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

;; In: AL = eight bits
;; Out: AX = each of them twice
;; Keeps: BX, CX, DX
;; Also: S21 (PCTR83)
.proc DoubleBits
    push dx
    push cx
    push bx
.if VERSION = 3
    sub dx, dx
.else
    mov dx, 0
.endif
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

;; Turns eight dots of modes 4 and 5 into a byte of a font: 1 for each dot that isn't 0.
;; In: DS:SI = the two bytes, SS:BP = where the byte goes
;; Out: BP = the byte after it
;; Also: S23 (PCTR83)
.proc ReadMediumRow
    mov ah, [si]
    mov al, [si+1]
    mov cx, $C000
    mov dl, 0
    NextDot:
    test cx, ax
    clc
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

;; Out: AX = the offset of page 0's cursor in the graphics memory, half of it with 320 dots
;; Also: S26 (PCTR83)
.proc FindGraphicsCursor
    mov ax, [CursorPositions]
    ; Falls into <FindGraphicsCharacter>.
.endproc

;; In: AH = a row, AL = a column
;; Out: AX = its offset in the graphics memory, half of it with 320 dots
;; Keeps: BX, CX, DX
;; Also: GRAPH_POSN (PCTR83)
.proc FindGraphicsCharacter
    push bx
    mov bx, ax
    mov al, ah
    mul byte [Columns]
    shl ax, 1                           ; four rows of bytes for each line
    shl ax, 1
    sub bh, bh
    add ax, bx
    pop bx
    ret
.endproc
