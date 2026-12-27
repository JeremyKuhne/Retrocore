; retrocore: style=strict

;; Interrupt $10's AH = 6 and 7: scrolling a window up or down. Each kind of memory has its own two routines, which
;; <MemoryKinds> chooses.

;; Interrupt $10, AH = 6: scrolls a window up.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute or the color for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones
.proc ScrollUp
    call ScrollWindowUp
    jmp ReturnFromDisplay
.endproc

;; Does what <ScrollUp> says, for <WriteTerminal> too.
;; In: what <ScrollUp> takes, DS = 0
.proc ScrollWindowUp
    call CheckLines
    mov ah, [DisplayMode]

    ; AH's bits, twice: SI = the mode * 2.
    mov si, ax
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shl si, 1
    cs
    mov si, [si+MemoryKinds-VGA_BASE]
    shl si, 1
    cmp si, 5*2
    jae Done
    cs
    call word [si+ScrollsUp-VGA_BASE]
    Done:
    ret
.endproc

;; What scrolls up, by the kind of memory.
ScrollsUp:
    .word ScrollWindowUp::Done-VGA_BASE
    .word ScrollTextUp-VGA_BASE
    .word ScrollCgaUp-VGA_BASE
    .word ScrollPlanesUp-VGA_BASE
    .word ScrollBytesUp-VGA_BASE

;; Scrolls a window up in the text modes, on whichever adapter is in use.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute for the new rows, CH and CL = the first row
;;     and column, DH and DL = the last ones, DS = 0
.proc ScrollTextUp
    mov bl, al
    call ChooseMemory
    mov ax, cx
    call FindWindow
    call MoveTextUp
    ret
.endproc

;; Moves the rows of a window of text up, and blanks the new ones.
;; In: what <FindWindow> gives, BL = the rows to scroll, or 0; BH = the attribute for the new rows
;; Out: DS = 0
.proc MoveTextUp
    push bx
    xor ch, ch
    cmp bl, 0
    je BlankAll
    add si, ax
    mov ah, dh                          ; the rows to move
    sub ah, bl
    NextRow:
    call CopyRow
    add si, bp
    add di, bp
    dec ah
    jne NextRow
    Blank:
    pop ax                              ; AH = the attribute
    mov al, $20
    NextBlank:
    call FillRow
    add di, bp
    dec bl
    jne NextBlank
    cs
    mov ds, [ZeroSegment-VGA_BASE]

    ; A CGA's picture goes on again. On the VGA, this port isn't there.
    cmp byte [DisplayMode], 7
    je Done
    mov al, [ModeRegister]
    mov dx, ColorModePort
    out dx, al
    Done:
    ret
    BlankAll:
    mov bl, dh
    jmps Blank
.endproc

;; Copies a row of a window of text.
;; In: DS:SI = where from, ES:DI = where to, DL = the columns, CH = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
.proc CopyRow
    mov cl, dl
    push si
    push di
    rep
    movsw
    pop di
    pop si
    ret
.endproc

;; Fills a row of a window of text.
;; In: AX = the character and the attribute, ES:DI = the row, DL = the columns, CH = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
.proc FillRow
    mov cl, dl
    push di
    rep
    stosw
    pop di
    ret
.endproc

;; Finds a window's place in the memory, its size, and how far to move. On a CGA in 80 columns, it waits for the
;; vertical retrace and turns the picture off.
;; In: AH and AL = the row and column to start from, BL = the rows to scroll, CH and CL = the window's first row and
;;     column, DH and DL = its last ones, DS = 0, ES = the display's memory
;; Out: AX = the bytes that BL's rows are, SI = DI = the address, DH = the window's rows, DL = its columns, BP = the
;;     bytes in a row, DS = ES
;; Keeps: BX, CX, ES
.proc FindWindow
    test byte [EgaState], WAIT_FOR_RETRACE
    je PictureOff
    push dx
    mov dh, VGA_PORTS
    mov dl, <ColorStatus
    push ax
    WaitForRetrace:
    in al, dx
    test al, 8
    je WaitForRetrace
    mov al, $25                         ; mode 2's bits, without the one for a picture
    mov dl, <ColorModePort
    out dx, al
    pop ax
    pop dx
    PictureOff:
    call FindCharacter
    add ax, [PageStart]                 ; AX = the row and column's address
    mov di, ax
    mov si, ax
    sub dx, cx
    inc dh
    inc dl
    mov bp, [Columns]
    add bp, bp
    mov al, bl
    mul byte [Columns]
    add ax, ax
    push es
    pop ds
    ret
.endproc

;; Scrolls a window up in modes 4 to 6. The even lines and the odd ones have 8K of the memory each.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the byte for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0, ES = the display's memory
.proc ScrollCgaUp
    mov bl, al
    call ChooseMemory
    mov ax, cx
    call FindCgaPlace
    mov di, ax

    ; DH = the pairs of lines, four in a row. In modes 4 and 5 a character is two bytes wide.
    sub dx, cx
    add dx, $0101
    shl dh, 1
    shl dh, 1
    cmp byte [DisplayMode], 6
    jae HaveBytes
    shl dl, 1
    shl di, 1
    HaveBytes:
    call MoveCgaUp
    ret
.endproc

;; Moves the rows of a window up in modes 4 to 6, and fills the new ones.
;; In: ES:DI = the window's first line, BL = the rows to scroll or 0, BH = the byte for the new ones, DH = the window's
;;     pairs of lines, DL = its bytes in a line
;; Out: DS = ES
.proc MoveCgaUp
    push es
    pop ds
    xor ch, ch
    shl bl, 1                           ; four pairs of lines in a row
    shl bl, 1
    je BlankAll
    mov al, bl
    mov ah, 80                          ; a line's bytes
    mul ah
    mov si, di
    add si, ax
    mov ah, dh                          ; the pairs to move
    sub ah, bl
    NextPair:
    call CopyLinePair

    ; Back from the odd line to the even one below.
    sub si, $2000-80
    sub di, $2000-80
    dec ah
    jne NextPair
    Blank:
    mov al, bh
    NextBlank:
    call FillLinePair
    sub di, $2000-80
    dec bl
    jne NextBlank
    ret
    BlankAll:
    mov bl, dh
    jmps Blank
.endproc

;; Copies an even line and the odd one after it, in modes 4 to 6.
;; In: DS:SI = where from, ES:DI = where to, DL = the bytes, CH = 0
;; Out: SI = $2000 more, at the odd line, DI = the same more
;; Keeps: AX, BX, DX, BP, DS, ES
.proc CopyLinePair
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

;; Fills an even line and the odd one after it, in modes 4 to 6.
;; In: AL = the byte, ES:DI = the line, DL = the bytes, CH = 0
;; Out: DI = $2000 more, at the odd line
;; Keeps: AX, BX, DX, SI, BP, DS, ES
.proc FillLinePair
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

;; Scrolls a window up in the modes with four planes.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
.proc ScrollPlanesUp
    mov bl, al
    mov ax, PLANES_SEGMENT
    mov es, ax
    mov ax, cx
    push bx
    mov bh, [DisplayPage]
    call FindPlanesPlace
    pop bx
    mov di, ax

    ; DH = the rows, DL = the columns.
    sub dx, cx
    add dx, $0101
    mov bp, [CharacterHeight]
    mov cx, [Columns]
    call MovePlanesUp
    ret
.endproc

;; Moves the rows of a window up in the planes, and fills the new ones.
;; In: ES:DI = the window's first line, BL = the rows to scroll or 0, BH = the color for the new ones, DH = the window's
;;     rows, DL = its columns, BP = a character's lines, CX = the bytes in a line
;; Out: DS = ES
.proc MovePlanesUp
    push es
    pop ds
    mov al, bl
    sub ah, ah
    push dx
    mul bp
    mul cx

    ; SI = as many rows further on, AX = the bytes in a line.
    mov si, di
    add si, ax
    pop dx
    mov ax, cx
    or bl, bl
    je BlankAll
    push ax

    ; CX = the lines to move. In write mode 1, a byte that is read goes from the four planes to the four planes.
    mov cl, dh
    sub cl, bl
    xor ch, ch
    push dx
    mov ax, cx
    mul bp
    mov cx, ax
    mov dx, GraphicsController
    mov ax, 1*256+GRAPHICS_MODE
    out dx, ax
    mov dl, <Sequencer
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    pop dx
    pop ax
    call CopyLinesUp
    push dx
    push ax
    mov dx, GraphicsController
    mov ax, GRAPHICS_MODE
    out dx, ax
    pop ax
    pop dx
    Fill:
    call FillRowsDown
    ret
    BlankAll:
    mov bl, dh
    jmps Fill
.endproc

;; Copies lines one after the other down the screen.
;; In: DS:SI = where from, ES:DI = where to, CX = the lines, DL = the bytes to copy in one, AX = the bytes from one to
;;     the next
;; Out: CX = 0, SI and DI = the lines after the last ones
;; Keeps: AX, BX, DX, BP, DS, ES
.proc CopyLinesUp
    push cx
    mov cl, dl
    xor ch, ch
    push si
    push di
    rep
    movsb
    pop di
    pop si
    add si, ax
    add di, ax
    pop cx
    loop CopyLinesUp
    ret
.endproc

;; Fills rows of characters in the planes with a color, going down.
;; In: ES:DI = the first line, BL = the rows, BH = the color, DL = the bytes to fill in a line, BP = a character's
;;     lines, AX = the bytes from a line to the next
;; Out: BX = 0
.proc FillRowsDown
    mov dh, bh
    sub bh, bh

    ; BX = the lines.
    push ax
    push dx
    mov ax, bx
    mul bp
    mov bx, ax
    pop dx
    pop ax
    NextLine:
    push ax
    call FillLine
    pop ax
    add di, ax
    dec bx
    jne NextLine
    mov dx, Sequencer
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    ret
.endproc

;; Fills a line in the planes with a color: with zeros in all four, and then with ones in the color's.
;; In: ES:DI = where it starts, or ends when the direction flag is set; DL = its bytes; DH = the color
;; Out: AL = $FF, CX = 0
;; Keeps: BX, DX, SI, DI, BP, DS, ES
.proc FillLine
    push dx
    mov dx, Sequencer
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    pop dx
    sub ax, ax
    mov cl, dl
    xor ch, ch
    push di
    rep
    stosb
    pop di
    mov ah, dh
    push dx
    mov dx, Sequencer
    mov al, MAP_MASK
    out dx, ax
    pop dx
    mov al, $FF
    mov cl, dl
    push di
    rep
    stosb
    pop di
    ret
.endproc

;; Scrolls a window up in mode 19, where a byte is a dot.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
.proc ScrollBytesUp
    mov bl, al
    mov ax, PLANES_SEGMENT
    mov es, ax
    mov ax, cx
    push bx
    push dx
    call FindBytesPlace
    pop dx
    pop bx
    mov di, ax

    ; DH = the rows, DL = the columns.
    sub dx, cx
    add dx, $0101
    mov bp, [CharacterHeight]
    mov cx, [Columns]
    call MoveBytesUp
    ret
.endproc

;; Moves the rows of a window up in mode 19, and fills the new ones.
;; In: ES:DI = the window's first line, BL = the rows to scroll or 0, BH = the color for the new ones, DH = the window's
;;     rows, DL = its columns, BP = a character's lines, CX = the columns in a line
;; Out: DS = ES
.proc MoveBytesUp
    push es
    pop ds
    mov al, bl
    sub ah, ah
    push dx
    mul bp
    mul cx
    shl ax, 1                           ; eight bytes in a column
    shl ax, 1
    shl ax, 1

    ; SI = as many rows further on, AX = the columns in a line.
    mov si, di
    add si, ax
    pop dx
    mov ax, cx
    or bl, bl
    je BlankAll
    push ax

    ; CX = the lines to move.
    mov cl, dh
    sub cl, bl
    xor ch, ch
    push dx
    mov ax, cx
    mul bp
    mov cx, ax
    pop dx
    pop ax
    call CopyByteLinesUp
    Fill:
    call FillByteRowsDown
    ret
    BlankAll:
    mov bl, dh
    jmps Fill
.endproc

;; Copies lines one after the other down the screen, in mode 19.
;; In: DS:SI = where from, ES:DI = where to, CX = the lines, DL = the columns to copy, AX = the columns in a line
;; Out: CX = 0, SI and DI = the lines after the last ones
;; Keeps: AX, BX, DX, BP, DS, ES
.proc CopyByteLinesUp
    push ax
    shl ax, 1
    shl ax, 1
    shl ax, 1
    NextLine:
    push cx
    mov cl, dl
    xor ch, ch
    shl cx, 1
    shl cx, 1
    shl cx, 1
    push si
    push di
    rep
    movsb
    pop di
    pop si
    add si, ax
    add di, ax
    pop cx
    loop NextLine
    pop ax
    ret
.endproc

;; Fills rows of characters with a color in mode 19, going down.
;; In: ES:DI = the first line, BL = the rows, BH = the color, DL = the columns to fill, BP = a character's lines, AX =
;;     the columns in a line
;; Out: BX = 0
.proc FillByteRowsDown
    mov dh, bh
    sub bh, bh

    ; BX = the lines.
    push ax
    push dx
    mov ax, bx
    mul bp
    mov bx, ax
    pop dx
    pop ax
    NextLine:
    call FillByteLine
    push ax
    shl ax, 1
    shl ax, 1
    shl ax, 1
    add di, ax
    dec bx
    pop ax
    jne NextLine
    ret
.endproc

;; Fills a line with a color in mode 19.
;; In: ES:DI = where it starts, or ends when the direction flag is set; DL = its columns; DH = the color
;; Out: CX = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
.proc FillByteLine
    push ax
    sub ax, ax
    mov cl, dl
    xor ch, ch
    shl cx, 1
    shl cx, 1
    shl cx, 1
    mov al, dh
    push di
    rep
    stosb
    pop di
    pop ax
    ret
.endproc

;; Interrupt $10, AH = 7: scrolls a window down.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute or the color for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones
.proc ScrollDown
    call ScrollWindowDown
    jmp ReturnFromDisplay
.endproc

;; Does what <ScrollDown> says.
;; In: what <ScrollDown> takes, DS = 0
.proc ScrollWindowDown
    call CheckLines
    mov ah, [DisplayMode]

    ; AH's bits, twice: SI = the mode * 2.
    mov si, ax
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shl si, 1
    cs
    mov si, [si+MemoryKinds-VGA_BASE]
    shl si, 1
    cmp si, 5*2
    jae Done
    cs
    call word [si+ScrollsDown-VGA_BASE]
    Done:
    ret
.endproc

;; What scrolls down, by the kind of memory.
ScrollsDown:
    .word ScrollWindowDown::Done-VGA_BASE
    .word ScrollTextDown-VGA_BASE
    .word ScrollCgaDown-VGA_BASE
    .word ScrollPlanesDown-VGA_BASE
    .word ScrollBytesDown-VGA_BASE

;; Scrolls a window down in the text modes, going from its last character to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute for the new rows, CH and CL = the first row
;;     and column, DH and DL = the last ones, DS = 0
.proc ScrollTextDown
    std
    mov bl, al
    call ChooseMemory
    mov ax, dx
    call FindWindow
    call MoveTextDown
    ret
.endproc

;; Moves the rows of a window of text down, and blanks the new ones.
;; In: what <FindWindow> gives for the last row and column, BL = the rows to scroll, or 0; BH = the attribute for the
;;     new rows; the direction flag is set
;; Out: DS = 0
.proc MoveTextDown
    push bx
    xor ch, ch
    cmp bl, 0
    je BlankAll
    sub si, ax
    mov ah, dh                          ; the rows to move
    sub ah, bl
    NextRow:
    call CopyRow
    sub si, bp
    sub di, bp
    dec ah
    jne NextRow
    Blank:
    pop ax                              ; AH = the attribute
    mov al, $20
    NextBlank:
    call FillRow
    sub di, bp
    dec bl
    jne NextBlank
    cs
    mov ds, [ZeroSegment-VGA_BASE]

    ; A CGA's picture goes on again. On the VGA, this port isn't there.
    cmp byte [DisplayMode], 7
    je Done
    mov al, [ModeRegister]
    mov dx, ColorModePort
    out dx, al
    Done:
    ret
    BlankAll:
    mov bl, dh
    jmps Blank
.endproc

;; Scrolls a window down in modes 4 to 6, going from its last byte to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the byte for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0, ES = the display's memory
.proc ScrollCgaDown
    std
    mov bl, al
    call ChooseMemory
    mov ax, dx
    call FindCgaPlace
    mov di, ax
    sub dx, cx
    add dx, $0101

    ; DH = the pairs of lines, four in a row. In modes 4 and 5 a character is two bytes wide.
    shl dh, 1
    shl dh, 1
    cmp byte [DisplayMode], 6
    jae HaveBytes
    shl dl, 1
    shl di, 1
    inc di                              ; the second of them
    HaveBytes:
    call MoveCgaDown
    ret
.endproc

;; Moves the rows of a window down in modes 4 to 6, and fills the new ones.
;; In: ES:DI = the end of the first line of the window's last row, BL = the rows to scroll or 0, BH = the byte for the
;;     new ones, DH = the window's pairs of lines, DL = its bytes in a line; the direction flag is set
;; Out: DS = ES, the direction flag is 0
.proc MoveCgaDown
    push es
    pop ds
    xor ch, ch
    add di, 3*80                        ; the row's last pair of lines
    shl bl, 1                           ; four pairs of lines in a row
    shl bl, 1
    je BlankAll
    mov al, bl
    mov ah, $50                         ; a line's bytes
    mul ah
    mov si, di
    sub si, ax
    mov ah, dh                          ; the pairs to move
    sub ah, bl
    NextPair:
    call CopyLinePair

    ; Back from the odd line to the even one above.
    sub si, $2000+80
    sub di, $2000+80
    dec ah
    jne NextPair
    Blank:
    mov al, bh
    NextBlank:
    call FillLinePair
    sub di, $2000+80
    dec bl
    jne NextBlank
    cld
    ret
    BlankAll:
    mov bl, dh
    jmps Blank
.endproc

;; Scrolls a window down in the modes with four planes, going from its last byte to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
.proc ScrollPlanesDown
    std
    mov bl, al
    mov ax, PLANES_SEGMENT
    mov es, ax

    ; DI = the last line of the last row, at the last column.
    mov ax, dx
    inc ah
    push bx
    mov bh, [DisplayPage]
    call FindPlanesPlace
    pop bx
    sub ax, [Columns]
    mov di, ax

    ; DH = the rows, DL = the columns.
    sub dx, cx
    add dx, $0101
    mov bp, [CharacterHeight]
    mov cx, [Columns]
    call MovePlanesDown
    ret
.endproc

;; Moves the rows of a window down in the planes, and fills the new ones.
;; In: ES:DI = the end of the window's last line, BL = the rows to scroll or 0, BH = the color for the new ones, DH =
;;     the window's rows, DL = its columns, BP = a character's lines, CX = the bytes in a line; the direction flag is
;;     set
;; Out: DS = ES, the direction flag is 0
.proc MovePlanesDown
    push es
    pop ds
    mov al, bl
    sub ah, ah
    push dx
    mul bp
    mul cx

    ; SI = as many rows further back, AX = the bytes in a line.
    mov si, di
    sub si, ax
    pop dx
    mov ax, cx
    or bl, bl
    je BlankAll
    push ax

    ; CX = the lines to move, in write mode 1.
    mov cl, dh
    sub cl, bl
    xor ch, ch
    push dx
    mov ax, cx
    mul bp
    mov cx, ax
    mov dx, GraphicsController
    mov ax, 1*256+GRAPHICS_MODE
    out dx, ax
    mov dl, <Sequencer
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    pop dx
    pop ax
    call CopyLinesDown
    push dx
    push ax
    mov dx, GraphicsController
    mov ax, GRAPHICS_MODE
    out dx, ax
    pop ax
    pop dx
    Fill:
    call FillRowsUp
    cld
    ret
    BlankAll:
    mov bl, dh
    jmps Fill
.endproc

;; Copies lines one after the other up the screen. The direction flag is set.
;; In: DS:SI = the end of the line to copy, ES:DI = the end of where it goes, CX = the lines, DL = the bytes to copy in
;;     one, AX = the bytes from one to the next
;; Out: CX = 0, SI and DI = the ends of the lines before the last ones
;; Keeps: AX, BX, DX, BP, DS, ES
.proc CopyLinesDown
    push cx
    mov cl, dl
    xor ch, ch
    push si
    push di
    rep
    movsb
    pop di
    pop si
    sub si, ax
    sub di, ax
    pop cx
    loop CopyLinesDown
    ret
.endproc

;; Fills rows of characters in the planes with a color, going up. The direction flag is set.
;; In: ES:DI = the end of the last line, BL = the rows, BH = the color, DL = the bytes to fill in a line, BP = a
;;     character's lines, AX = the bytes from a line to the next
;; Out: BX = 0
.proc FillRowsUp
    mov dh, bh
    sub bh, bh

    ; BX = the lines.
    push ax
    push dx
    mov ax, bx
    mul bp
    mov bx, ax
    pop dx
    pop ax
    NextLine:
    push ax
    call FillLine
    pop ax
    sub di, ax
    dec bx
    jne NextLine
    mov dx, Sequencer
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    ret
.endproc

;; Scrolls a window down in mode 19, going from its last byte to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0
.proc ScrollBytesDown
    std
    mov bl, al
    mov ax, PLANES_SEGMENT
    mov es, ax

    ; DI = the last line of the last row, at the last dot of the last column.
    mov ax, dx
    inc ah
    push bx
    push dx
    call FindBytesPlace
    pop dx
    mov bx, [Columns]
    shl bx, 1
    shl bx, 1
    shl bx, 1
    sub ax, bx
    add ax, 7
    pop bx
    mov di, ax

    ; DH = the rows, DL = the columns.
    sub dx, cx
    add dx, $0101
    mov bp, [CharacterHeight]
    mov cx, [Columns]
    call MoveBytesDown
    ret
.endproc

;; Moves the rows of a window down in mode 19, and fills the new ones.
;; In: ES:DI = the end of the window's last line, BL = the rows to scroll or 0, BH = the color for the new ones, DH =
;;     the window's rows, DL = its columns, BP = a character's lines, CX = the columns in a line; the direction flag is
;;     set
;; Out: DS = ES, the direction flag is 0
.proc MoveBytesDown
    push es
    pop ds
    mov al, bl
    sub ah, ah
    push dx
    mul bp
    mul cx
    shl ax, 1                           ; eight bytes in a column
    shl ax, 1
    shl ax, 1

    ; SI = as many rows further back, AX = the columns in a line.
    mov si, di
    sub si, ax
    pop dx
    mov ax, cx
    or bl, bl
    je BlankAll
    push ax

    ; CX = the lines to move.
    mov cl, dh
    sub cl, bl
    xor ch, ch
    push dx
    mov ax, cx
    mul bp
    mov cx, ax
    pop dx
    pop ax
    call CopyByteLinesDown
    Fill:
    call FillByteRowsUp
    cld
    ret
    BlankAll:
    mov bl, dh
    jmps Fill
.endproc

;; Copies lines one after the other up the screen, in mode 19. The direction flag is set.
;; In: DS:SI = the end of the line to copy, ES:DI = the end of where it goes, CX = the lines, DL = the columns to copy,
;;     AX = the columns in a line
;; Out: CX = 0, SI and DI = the ends of the lines before the last ones
;; Keeps: AX, BX, DX, BP, DS, ES
.proc CopyByteLinesDown
    push ax
    shl ax, 1
    shl ax, 1
    shl ax, 1
    NextLine:
    push cx
    mov cl, dl
    xor ch, ch
    shl cx, 1
    shl cx, 1
    shl cx, 1
    push si
    push di
    rep
    movsb
    pop di
    pop si
    sub si, ax
    sub di, ax
    pop cx
    loop NextLine
    pop ax
    ret
.endproc

;; Fills rows of characters with a color in mode 19, going up. The direction flag is set.
;; In: ES:DI = the end of the last line, BL = the rows, BH = the color, DL = the columns to fill, BP = a character's
;;     lines, AX = the columns in a line
;; Out: BX = 0
.proc FillByteRowsUp
    mov dh, bh
    sub bh, bh

    ; BX = the lines.
    push ax
    push dx
    mov ax, bx
    mul bp
    mov bx, ax
    pop dx
    pop ax
    NextLine:
    call FillByteLine
    push ax
    shl ax, 1
    shl ax, 1
    shl ax, 1
    sub di, ax
    dec bx
    pop ax
    jne NextLine
    ret
.endproc

;; Makes the number of rows to scroll 0, which blanks the window, when it is all the rows that the window has.
;; In: AL = the rows to scroll, CH = the window's first row, DH = its last
;; Out: AL = the rows, or 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc CheckLines
    push ax
    mov ah, dh
    sub ah, ch
    inc ah
    cmp ah, al
    pop ax
    jne Done
    sub al, al
    Done:
    ret
.endproc
