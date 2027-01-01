; retrocore: style=strict

;; Dots, scrolling and characters in the graphics modes.

;; In: DX = the row, CX = the column
;; Out: AL = the dot's color
;; Also: READ_DOT (PCAT86)
.proc ReadDot
    call FindDot
    es
    mov al, [si]
    and al, ah
    shl al, cl
    mov cl, dh
    rol al, cl
    jmp ReturnFromDisplay
.endproc

;; In: DX = the row, CX = the column, AL = the color, and bit 7 to combine it with what is there by an exclusive or
;; Also: WRITE_DOT (PCAT86)
.proc WriteDot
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
    jmp ReturnFromDisplay
    ;; Also: R2 (PCAT86)
    Combine:
    xor al, cl
    jmps Store
.endproc

;; In: DX = the row, CX = the column, AL = a color
;; Out: SI = the dot's offset, AH = the mask of its bits, CL = how far they are from the top, DH = how many there are,
;;     AL = the color at the top
;; Also: R3 (PCAT86)
.proc FindDot
    xchg ax, si
    mov al, 40
    mul dl
    test al, 8                          ; row * 40 is odd in bit 3 when the row is odd
    jz HaveRow
    add ax, $1FD8
    ;; Also: R4 (PCAT86)
    HaveRow:
    xchg ax, si
    mov dx, cx
    mov bx, $02C0
    mov cx, $0302
    cmp byte [DisplayMode], 6
    jc HaveMode
    mov bx, $0180
    mov cx, $0703
    ;; Also: R5 (PCAT86)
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
    jnz NextBit
    mov ah, bl
    shr ah, cl
    ret
.endproc

;; <ScrollUp> in the graphics modes.
;; In: AL = the number of lines, or 0 to clear the window, CX = its top left corner, DX = its bottom right one, BH = the
;;     byte to clear with
;; Also: GRAPHICS_UP (PCAT86)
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
    ;; Also: R7 (PCAT86)
    HaveSize:
    push es
    pop ds
    sub ch, ch
    shl bl, 1
    shl bl, 1
    jz ClearWindow
    mov al, 80                          ; the bytes in a dot row
    mul bl
    mov si, di
    add si, ax
    mov ah, dh
    sub ah, bl
    ;; Also: R8 (PCAT86)
    NextRows:
    call MoveRows
    sub si, $1FB0                       ; the next pair
    sub di, $1FB0
    dec ah
    jnz NextRows
    ;; Also: R9 (PCAT86)
    FillRows:
    mov al, bh
    ;; Also: R10 (PCAT86)
    NextClear:
    call ClearRows
    sub di, $1FB0
    dec bl
    jnz NextClear
    jmp ReturnFromDisplay
    ;; Also: R11 (PCAT86)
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
    ;; Also: R12 (PCAT86)
    HaveSize:
    push es
    pop ds
    sub ch, ch
    add di, 240                         ; to the line's last pair of dot rows
    shl bl, 1
    shl bl, 1
    jz ClearWindow
    mov al, 80
    mul bl
    mov si, di
    sub si, ax
    mov ah, dh
    sub ah, bl
    ;; Also: R13 (PCAT86)
    NextRows:
    call MoveRows
    sub si, $2050
    sub di, $2050
    dec ah
    jnz NextRows
    FillRows:
    mov al, bh
    ;; Also: R15 (PCAT86)
    NextClear:
    call ClearRows
    sub di, $2050
    dec bl
    jnz NextClear
    jmp ReturnFromDisplay
    ;; Also: R16 (PCAT86)
    ClearWindow:
    mov bl, dh
    jmps FillRows
.endproc

;; Moves a pair of dot rows, an even and an odd one.
;; In: DS:SI = the even one, ES:DI = where it goes, DL = the bytes in a row, CH = 0
;; Out: SI = the odd one, DI = where that went, CX = 0
;; Also: R17 (PCAT86)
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
;; Also: R18 (PCAT86)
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
;; Also: GRAPHICS_WRITE (PCAT86)
.proc WriteGraphicsCharacter
    mov ah, 0
    push ax
    call FindGraphicsCursor
    mov di, ax
    pop ax
    cmp al, $80
    jae UpperHalf
    mov si, Font-ROM_BASE
    push cs
    jmps HaveFont

    ; Characters 128 to 255 are where <FontVector> says.
    ;; Also: S1 (PCAT86)
    UpperHalf:
    sub al, $80
    push ds
    sub si, si
    mov ds, si
    lds si, [FontVector]
    mov dx, ds
    pop ds
    push dx
    or dx, si
    jnz HaveFont
    pop ax                              ; nowhere: 0, so that all of them show as character 0
    mov si, Font-ROM_BASE
    push cs
    ;; Also: S2 (PCAT86)
    HaveFont:
    shl ax, 1                           ; eight bytes for each
    shl ax, 1
    shl ax, 1
    add si, ax
    cmp byte [DisplayMode], 6
    pop ds
    jc Medium

    ; Mode 6: a byte of the font is eight dots.
    ;; Also: S3 (PCAT86)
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
    and bl, 3
    mov al, $55
    mul bl                              ; the color four times over
    mov bl, al
    mov bh, al
    NextCharacter:
    push di
    push si
    mov dh, 4
    NextMediumRows:
    lodsb
    call DoubleBits
    and ax, bx                          ; BL's color where the font has a 1
    xchg ah, al
    test dl, $80
    jz StoreEven
    es
    xor ax, [di]
    ;; Also: S10 (PCAT86)
    StoreEven:
    es
    mov [di], ax
    lodsb
    call DoubleBits
    and ax, bx
    xchg ah, al
    test dl, $80
    jz StoreMediumOdd
    es
    xor ax, [di+$2000]
    StoreMediumOdd:
    es
    mov [di+$2000], ax
    add di, 80
    dec dh
    jnz NextMediumRows
    pop si
    pop di
    inc di
    inc di
    loop NextCharacter
    jmp ReturnFromDisplay
.endproc

;; Finds the character that is drawn at page 0's cursor in the graphics modes.
;; Out: AL = the character, or 0 when none looks like that
;; Also: GRAPHICS_READ (PCAT86)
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
    Medium:
    shl si, 1                           ; two bytes for a character
    mov dh, 4
    NextRows:
    call ReadMediumRow
    add si, $1FFE                       ; <ReadMediumRow> went two on
    call ReadMediumRow
    sub si, $1FB2
    dec dh
    jnz NextRows
    Match:
    mov di, Font-ROM_BASE
    push cs
    pop es
    sub bp, 8                           ; back to the first of the eight
    mov si, bp
    mov al, 0
    SearchFont:
    push ss
    pop ds
    mov dx, 128

    ; Compare the eight bytes with each character of the font.
    TryCharacter:
    push si
    push di
    mov cx, 4
    rep
    cmpsw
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

;; In: AL = eight bits
;; Out: AX = each of them twice
;; Keeps: BX, CX, DX
;; Also: S21 (PCAT86)
.proc DoubleBits
    push cx
    mov cx, 8
    NextBit:
    ror al, 1

    ; Into BP twice: the shift to the right repeats its highest bit.
    rcr bp, 1
    sar bp, 1
    loop NextBit
    xchg ax, bp
    pop cx
    ret
.endproc

;; Turns eight dots of modes 4 and 5 into a byte of a font: 1 for each dot that isn't 0.
;; In: DS:SI = the two bytes, SS:BP = where the byte goes
;; Out: BP = the byte after it
;; Also: S23 (PCAT86)
.proc ReadMediumRow
    lodsw
    xchg al, ah
    mov cx, $C000
    mov dl, 0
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

;; Out: AX = the offset of page 0's cursor in the graphics memory, half of it with 320 dots
;; Also: S26 (PCAT86)
.proc FindGraphicsCursor
    mov ax, [CursorPositions]
    ; Falls into <FindGraphicsCharacter>.
.endproc

;; In: AH = a row, AL = a column
;; Out: AX = its offset in the graphics memory, half of it with 320 dots
;; Keeps: BX, CX, DX
;; Also: GRAPH_POSN (PCAT86)
.proc FindGraphicsCharacter
    push bx
    mov bx, ax
    mov al, [Columns]                   ; four rows of bytes for each line
    mul ah
    shl ax, 1
    shl ax, 1
    sub bh, bh
    add ax, bx
    pop bx
    ret
.endproc
