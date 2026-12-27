; retrocore: style=strict

;; The parts of interrupt $10 that move and draw characters in the graphics modes. Modes 4 to 6 and 8 keep the lines in
;; two banks of 8K, with every second line in each; modes 9 and 10 in four banks, with every fourth. A line is 80 bytes
;; in two banks and 160 in four. The addresses are offsets in the segment of <MONOCHROME_MEMORY>, where the display's
;; memory starts at $8000, so all 32K of it are in reach.

;; The segment for the addresses of the graphics modes.
DisplaySegment:
    .word MONOCHROME_MEMORY

;; Scrolls a window in a graphics mode, for <ScrollWindow>.
;; In: AH = the window's columns, AL = how many rows to scroll, or 0 to clear the window, DH = the window's last row, or
;;     anything when it scrolls down, DL = its last column, CH = its first row, on the stack the direction, 0 up or 1
;;     down, and then what <SaveRegisters> put there
.proc ScrollGraphics
    cs
    mov es, [DisplaySegment-ROM_BASE]

    ; When it scrolls up, the end is the last row's; when it scrolls down, the first one's.
    cmp word [bp+0], 0
    je FindEnd
    mov dh, ch

    ; The place after the last column, which can be the start of the next row.
    FindEnd:
    inc dl
    push ax
    mov ax, [Columns]
    mov ch, al
    pop ax
    cmp dl, ch
    jne SameRow
    inc dh
    xor dl, dl
    call FindGraphicsPlace
    jmps LastBank

    ; From the first of the character's lines to the last one of its bank.
    SameRow:
    call FindGraphicsPlace
    add bx, $00F0
    cmp byte [DisplayMode], 9
    jb LastBank
    sub bx, 80

    ; And to the last bank.
    LastBank:
    add bh, 32
    cmp byte [DisplayMode], 9
    jb FindStart
    add bh, 64

    ; [BP] is where the last row's last line ends. The direction is at [BP+4] now, the window's first row and column at
    ; [BP+18] and its last ones at [BP+16].
    FindStart:
    push bx
    mov bp, sp
    xor ch, ch
    cmp word [bp+4], 0
    je FromRow
    mov ch, [bp+17]
    sub ch, [bp+19]

    ; DI: the first row to write.
    FromRow:
    mov dx, [bp+18]
    add dh, ch
    push cx
    call FindGraphicsPlace
    mov di, bx
    pop cx

    ; How many rows less 1.
    mov dh, [bp+17]
    sub dh, [bp+19]
    cmp dh, 0
    jne FindSource
    jmp ClearRow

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
    call FindGraphicsPlace
    mov si, bx
    xor cx, cx
    cmp al, 0
    jne MoveRow
    jmp ClearRow

    ; CL: the bytes of a line: a character has 1 in mode 6, 2 in modes 4, 5 and 10, and 4 in modes 8 and 9.
    MoveRow:
    push si
    push di
    push ds
    xor bx, bx
    mov cl, ah
    cmp byte [DisplayMode], 6
    je HaveBytes
    cmp byte [DisplayMode], 8
    jb Twice
    cmp byte [DisplayMode], 10
    jae Twice
    shl cl, 1
    Twice:
    shl cl, 1

    ; DL: the character's lines in each bank, 4, or 2 in four banks.
    HaveBytes:
    mov dh, [DisplayMode]
    push ax
    mov ax, es
    mov ds, ax
    pop ax
    mov dl, 4
    cmp dh, 9
    jb MoveLines
    mov dl, 2

    ; The line in the first bank and the second one.
    MoveLines:
    mov si, [bp-2]
    mov di, [bp-4]
    add si, bx
    add di, bx
    push cx
    rep
    movsb
    pop cx
    mov si, [bp-2]
    mov di, [bp-4]
    add si, $2000
    add di, $2000
    add si, bx
    add di, bx
    push cx
    rep
    movsb
    pop cx
    cmp dh, 9

    ; And in the third and fourth.
    jb NextLineOfTwo
    mov si, [bp-2]
    mov di, [bp-4]
    add si, $4000
    add di, $4000
    add si, bx
    add di, bx
    push cx
    rep
    movsb
    pop cx
    mov si, [bp-2]
    mov di, [bp-4]
    add si, $6000
    add di, $6000
    add si, bx
    add di, bx
    push cx
    rep
    movsb
    pop cx
    add bx, $00A0
    jmps NextLine
    nop
    NextLineOfTwo:
    add bx, 80
    NextLine:
    dec dl
    jne MoveLines

    ; Until the source is at the end.
    pop ds
    cmp si, [bp+0]
    je LastRow
    pop di
    pop si
    call NextGraphicsRow
    jmp MoveRow
    LastRow:
    pop di
    pop si
    call NextGraphicsRow

    ; The rows that are left get the color in BH, at [BP+21] now.
    ClearRow:
    push di
    mov al, [bp+21]
    xor bx, bx
    mov cl, ah
    mov dx, 4
    cmp byte [DisplayMode], 9
    jb ClearBytes
    mov dx, 2
    ClearBytes:
    cmp byte [DisplayMode], 6
    je ClearLines
    cmp byte [DisplayMode], 8
    jb ClearTwice
    cmp byte [DisplayMode], 10
    jae ClearTwice
    shl cl, 1
    ClearTwice:
    shl cl, 1

    ; The lines of a row in the first two banks.
    ClearLines:
    mov di, [bp-2]
    add di, bx
    push cx
    rep
    stosb
    pop cx
    mov di, [bp-2]
    add di, $2000
    add di, bx
    push cx
    rep
    stosb
    pop cx

    ; And in the other two.
    cmp byte [DisplayMode], 9
    jb ClearNextOfTwo
    mov di, [bp-2]
    add di, $4000
    add di, bx
    push cx
    rep
    stosb
    pop cx
    mov di, [bp-2]
    add di, $6000
    add di, bx
    push cx
    rep
    stosb
    pop cx
    add bx, $00A0
    jmps ClearNext
    nop
    ClearNextOfTwo:
    add bx, 80
    ClearNext:
    dec dx
    jne ClearLines
    cmp di, [bp+0]
    je Return
    pop di
    call NextGraphicsRow
    jmps ClearRow
    Return:
    pop di
    pop bx
    ret
.endproc

;; Finds which character is at the cursor's place in a graphics mode: gathers the dots that aren't of color 0, and looks
;; for that shape in <Font> and then in <HighFont>, or where the program put them.
;; In: DH = the row, DL = the column
;; Out: AL = the character, or 0 when there is none like it, AH = the bits of all colors in it, or 0 then
.proc ReadGraphicsCharacter
    call FindGraphicsPlace

    ; Room for the eight lines at [BP], and the colors at [BP+8] later.
    sub sp, 10
    mov bp, sp
    push bx
    xor bx, bx

    ; DL: the colors' bits so far.
    mov cx, 8
    xor dl, dl
    NextLine:
    pop si
    push si
    add si, bx
    push es
    cs
    mov es, [DisplaySegment-ROM_BASE]
    cmp byte [DisplayMode], 6
    jne NotMode6
    jmp Mode6
    NotMode6:
    cmp byte [DisplayMode], 10
    jne Mode4
    jmp Mode10

    ; Modes 4 and 5: eight dots of two bits.
    Mode4:
    cmp byte [DisplayMode], 8
    jae Mode8
    es
    mov ax, [si]
    inc si
    inc si
    xchg ah, al
    push bx
    push cx
    mov cx, 8
    xor dh, dh
    Dot4:
    xor bl, bl
    shl dh, 1
    shl ax, 1
    jae LowBit4
    or dl, 2
    mov bl, 1
    LowBit4:
    shl ax, 1
    jae Join4
    or dl, 1
    mov bl, 1
    Join4:
    cmp bl, 0
    je NextDot4
    or dh, 1
    NextDot4:
    loop Dot4
    pop cx
    pop bx
    mov al, dh
    jmps HaveLine

    ; Modes 8 and 9: eight dots of four bits.
    Mode8:
    push bx
    push cx
    xor dh, dh
    mov cx, 2
    HalfLine:
    push cx
    mov cx, 4
    es
    mov ax, [si]
    inc si
    inc si
    xchg ah, al
    Dot8:
    xor bl, bl
    shl dh, 1
    shl ax, 1
    jae Bit2
    or dl, 8
    mov bl, 1
    Bit2:
    shl ax, 1
    jae Bit1
    or dl, 4
    mov bl, 1
    Bit1:
    shl ax, 1
    jae Bit0
    or dl, 2
    mov bl, 1
    Bit0:
    shl ax, 1
    jae Join8
    or dl, 1
    mov bl, 1
    Join8:
    cmp bl, 0
    je NextDot8
    or dh, 1
    NextDot8:
    loop Dot8
    pop cx
    loop HalfLine
    pop cx
    pop bx
    mov al, dh
    jmps HaveLine

    ; Mode 10: a byte for each of a color's two bits.
    Mode10:
    es
    mov al, [si]
    cmp al, 0
    je SecondPlane
    or dl, 1
    SecondPlane:
    es
    mov ah, [si+1]
    cmp ah, 0
    je JoinPlanes
    or dl, 2
    JoinPlanes:
    or al, ah
    jmps HaveLine
    nop

    ; Mode 6: a bit is a dot.
    Mode6:
    es
    mov al, [si]
    inc si
    cmp al, 0
    je HaveLine
    mov dl, 1

    ; The next line is in the next bank, or after the last bank 80 or 160 bytes on in the first one.
    HaveLine:
    pop es
    cmp byte [DisplayMode], 9
    jb TwoBanks
    cmp cx, 5
    jne NextBank
    sub bx, $5F60
    jmps StoreLine
    nop
    TwoBanks:
    test cx, 1
    jne FirstBank
    NextBank:
    add bh, 32
    jmps StoreLine
    FirstBank:
    sub bx, $1FB0
    StoreLine:
    mov [bp+0], al
    inc bp
    loop FarNextLine
    jmps LookLow
    nop
    FarNextLine:
    jmp NextLine

    ; Characters 0 to 127, where <LowFontVector> says.
    LookLow:
    sub bp, 8
    mov [bp+8], dl
    xor ax, ax
    mov es, ax
    mov bx, LowFontVector
    es
    mov di, [bx]
    es
    mov ax, [bx+2]
    mov es, ax
    xor cx, cx
    push ds
    mov ax, ss
    mov ds, ax
    xor ax, ax
    jmps CompareLow
    NextLow:
    inc ax
    cmp ax, $007F
    ja LookHigh
    CompareLow:
    mov si, bp
    mov cx, 4
    rep
    cmpsw
    je MaybeLow
    add di, cx
    add di, cx
    jmps NextLow
    MaybeLow:
    cmp cx, 0
    jne NextLow
    jmps Found

    ; Characters 128 to 255, where <FontVector> says.
    LookHigh:
    xor ax, ax
    mov es, ax
    mov bx, FontVector
    es
    mov di, [bx]
    es
    mov ax, [bx+2]
    mov es, ax
    xor cx, cx
    mov ax, ss
    mov ds, ax
    xor ax, ax
    jmps CompareHigh
    NextHigh:
    inc ax
    cmp ax, $007F
    ja None
    CompareHigh:
    mov si, bp
    mov cx, 4
    rep
    cmpsw
    je MaybeHigh
    add di, cx
    add di, cx
    jmps NextHigh
    MaybeHigh:
    cmp cx, 0
    jne NextHigh

    ; It is one of the second half.
    add ax, $0080
    jmps Found
    None:
    pop ds
    xor ax, ax
    jmps Return
    Found:
    pop ds
    mov ah, [bp+8]
    Return:
    add sp, 10
    pop bx
    ret
.endproc

;; Writes a character from the cursor's place on in a graphics mode, as often as wanted, over the ends of lines, but not
;; past the screen's end.
;; In: AL = the character, AH = its color, with bit 7 set to turn the bits over that it has, CX = how often, DH = the
;;     row, DL = the column
.proc WriteGraphicsCharacter
    ; The dot's place instead of the character's.
    mov bx, cx
    call FindDotOfCharacter
    push cx
    push dx
    push bx
    push ax
    cmp al, 127
    jbe LowHalf

    ; Characters 128 to 255 are in the other half of the font.
    pop ax
    sub al, $80
    push ax
    xor ax, ax
    mov es, ax
    mov bx, FontVector
    es
    mov si, [bx]
    es
    mov ax, [bx+2]
    mov es, ax
    jmps HaveFont
    LowHalf:
    xor ax, ax
    mov es, ax
    mov bx, LowFontVector
    es
    mov si, [bx]
    es
    mov ax, [bx+2]
    mov es, ax

    ; SI: its eight lines.
    HaveFont:
    pop ax
    xor bh, bh
    mov bl, al
    shl bx, 1
    shl bx, 1
    shl bx, 1
    add si, bx
    jmps Draw

    ; The next character is eight dots on.
    NextCharacter:
    mov bp, cx
    pop dx
    pop cx

    ; BX: the dots of a line.
    sub si, 8
    mov bx, 160
    cmp byte [DisplayMode], 8
    je HaveWidth
    mov bx, $0140
    cmp byte [DisplayMode], 9
    je HaveWidth
    cmp byte [DisplayMode], 6
    jb HaveWidth
    mov bx, $0280

    ; At a line's end it goes on in the next row, until the 200 lines are over.
    HaveWidth:
    add cx, 8
    cmp cx, bx
    jne SameLine
    add dx, 8
    xor cx, cx
    cmp dx, $00C8
    jne SameLine
    ret
    SameLine:
    push cx
    push dx
    push bp
    Draw:
    call FindDotPlace
    mov di, bx
    push di
    mov bp, sp
    xor bx, bx
    mov cx, 8
    cmp byte [DisplayMode], 8
    jne Not8
    jmp DrawWide
    Not8:
    cmp byte [DisplayMode], 9
    jne Not9
    jmps DrawWide
    nop
    Not9:
    cmp byte [DisplayMode], 10
    jne NextLine
    jmp DrawWideFar

    ; Modes 4 to 6. In modes 4 and 5 each dot becomes the two bits of AH.
    NextLine:
    es
    mov dl, [si]
    inc si
    cmp byte [DisplayMode], 6
    je HaveDots
    push cx
    mov cx, 8
    mov al, dl
    xor dx, dx
    WidenDot:
    shl dx, 1
    shl dx, 1
    shl al, 1
    jae NextDot
    push ax
    and ah, 3
    or dl, ah
    pop ax
    NextDot:
    loop WidenDot
    pop cx

    ; After the exchange AX has the dots, and DH the color.
    HaveDots:
    push es
    cs
    mov es, [DisplaySegment-ROM_BASE]
    push ax
    xchg ax, dx
    mov di, [bp+0]
    add di, bx
    cmp byte [DisplayMode], 6
    je PutOne
    xchg ah, al
    test dh, $80
    je PutTwo
    es
    xor [di], ax
    inc di
    inc di
    jmps LineDone
    PutTwo:
    stosw
    jmps LineDone
    PutOne:
    test dh, $80
    je StoreOne
    es
    xor [di], al
    inc di
    jmps LineDone
    StoreOne:
    stosb

    ; The next line is in the other bank.
    LineDone:
    pop ax
    pop es
    test cx, 1
    jne FirstBank
    add bh, 32
    jmps LoopLines
    FirstBank:
    sub bx, $1FB0
    LoopLines:
    loop NextLine
    Drawn:
    pop di
    pop cx
    loop FarNext
    pop dx
    pop cx
    ret
    FarNext:
    jmp NextCharacter

    ; Modes 8 to 10.
    DrawWide:
    mov cx, 8
    NextWideLine:
    push cx
    es
    mov dl, [si]
    inc si
    mov al, dl
    push es
    push bx
    cs
    mov es, [DisplaySegment-ROM_BASE]
    mov di, [bp+0]
    add di, bx

    ; Mode 10: a byte for each of the color's two bits.
    cmp byte [DisplayMode], 10
    jne FourBits
    xchg ax, dx
    mov ah, al
    test dh, 1
    jne SecondBit
    mov al, 0
    SecondBit:
    test dh, 2
    jne PutPlanes
    mov ah, 0
    PutPlanes:
    test dh, $80
    je StorePlanes
    es
    xor [di], ax
    inc di
    inc di
    jmps PlanesDone
    nop
    StorePlanes:
    stosw
    PlanesDone:
    xchg ax, dx
    jmps WideLineDone
    nop

    ; Modes 8 and 9: two dots in a byte, so four bytes in all.
    FourBits:
    call ExpandColor
    mov dx, bx
    call ExpandColor
    mov cx, 2
    PutPart:
    xchg ax, dx
    xchg ah, al
    test dh, $80
    je StorePart
    es
    xor [di], ax
    inc di
    inc di
    jmps NextPart
    nop
    StorePart:
    stosw
    NextPart:
    xchg ax, dx
    mov dx, bx
    loop PutPart

    ; The next line is in the next bank, or in the first one again.
    WideLineDone:
    pop bx
    pop es
    pop cx
    cmp byte [DisplayMode], 8
    jne FourBanks
    test cx, 1
    jne WideFirstBank
    add bh, 32
    jmps LoopWide
    nop
    WideFirstBank:
    sub bx, $1FB0
    LoopWide:
    loop NextWideLine
    jmp Drawn
    FourBanks:
    cmp cx, 5
    jne WideNextBank
    sub bx, $5F60
    jmps FarLoop
    nop
    WideNextBank:
    add bh, 32
    FarLoop:
    jmps LoopWide
.endproc

;; Turns four dots into 16 bits: the color for each dot of 1.
;; In: AL = the dots, in its high half, AH = the color, in its low half
;; Out: BX = the bits, AL = the next four dots, in its high half, CX = 0
;; Keeps: DX
.proc ExpandColor
    xor bx, bx
    mov cx, 4
    NextDot:
    shl bx, 1
    shl bx, 1
    shl bx, 1
    shl bx, 1
    shl al, 1
    jae Next
    push ax
    and ah, $0F
    or bl, ah
    pop ax
    Next:
    loop NextDot
    ret
.endproc

;; A step on the way to mode 10 in <WriteGraphicsCharacter>.
.proc DrawWideFar
    jmp WriteGraphicsCharacter::DrawWide
.endproc
