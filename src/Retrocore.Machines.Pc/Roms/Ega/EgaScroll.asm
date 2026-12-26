; retrocore: style=strict

;; Scrolling a window of the screen.

;; Makes the number of rows to scroll 0, which blanks the window, when it is all the rows that the window has.
;; In: AL = the rows to scroll, CH = the window's first row, DH = its last
;; Out: AL = the rows, or 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: FLTA (EGATR84)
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

;; Copies lines of dots in the planes, one after the other down the screen.
;; In: DS:SI = where from, ES:DI = where to, CX = the lines, DL = the bytes in one
;; Out: SI = the line after the last one copied, DI = the line after the last one written
;; Keeps: AX, BX, DX, BP, DS, ES
;; Also: CRANK (EGATR84)
.proc CopyLinesUp
    push bx
    push ds
    call SetDataSegment
    mov bx, [Columns]
    pop ds
    NextLine:
    push cx
    mov cl, dl
    sub ch, ch
    push si
    push di
    rep
    movsb
    pop di
    pop si
    add si, bx
    add di, bx
    pop cx
    loop NextLine
    pop bx
    ret
.endproc

;; Copies lines of dots in the planes, one after the other up the screen. The direction flag is set.
;; In: DS:SI = the end of the line to copy, ES:DI = the end of where it goes, CX = the lines, DL = the bytes in one
;; Out: SI = the line before the last one copied, DI = the line before the last one written
;; Keeps: AX, BX, DX, BP, DS, ES
;; Also: CRANK_4 (EGATR84)
.proc CopyLinesDown
    push bx
    push ds
    call SetDataSegment
    mov bx, [Columns]
    pop ds
    NextLine:
    push cx
    mov cl, dl
    sub ch, ch
    push si
    push di
    rep
    movsb
    pop di
    pop si
    sub si, bx
    sub di, bx
    pop cx
    loop NextLine
    pop bx
    ret
.endproc

;; Fills a line of dots in the planes with a color.
;; In: ES:DI = where it starts, or ends when the direction flag is set; DL = its bytes; DH = the color
;; Keeps: BX, DX, SI, DI, BP, DS, ES
;; Also: PART_1 (EGATR84)
.proc FillLine
    ; All four planes to 0.
    push dx
    mov dh, EGA_PORTS
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+$0F
    call OutIndexed
    pop dx
    sub ax, ax
    mov cl, dl
    sub ch, ch
    push di
    rep
    stosb
    pop di

    ; And the color's planes to 1.
    mov al, dh
    push dx
    mov dh, EGA_PORTS
    mov dl, <Sequencer
    mov ah, MAP_MASK
    call OutIndexed
    pop dx
    mov al, $FF
    mov cl, dl
    push di
    rep
    stosb
    pop di
    ret
.endproc

;; Lets the processor write all four planes.
;; Keeps: BX, CX, SI, DI, BP, DS, ES
;; Also: BLNK_2 (EGATR84)
.proc ChooseAllPlanes
    mov dh, EGA_PORTS
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+$0F
    call OutIndexed
    ret
.endproc

;; Fills rows of characters in the planes with a color, going down.
;; In: ES:DI = the first line, BL = the rows, BH = the color, DL = the bytes in a line
;; Keeps: SI, BP, DS, ES
;; Also: BLNK_3 (EGATR84)
.proc FillRowsDown
    push ds
    call SetDataSegment
    mov dh, bh
    sub bh, bh

    ; BX = the lines.
    push ax
    push dx
    mov ax, bx
    mul word [CharacterHeight]
    mov bx, ax
    pop dx
    pop ax
    pop ds
    NextLine:
    call FillLine
    push ds
    call SetDataSegment
    add di, [Columns]
    pop ds
    dec bx
    jne NextLine
    call ChooseAllPlanes
    ret
.endproc

;; Fills rows of characters in the planes with a color, going up. The direction flag is set.
;; In: ES:DI = the end of the last line, BL = the rows, BH = the color, DL = the bytes in a line
;; Keeps: SI, BP, DS, ES
;; Also: BLNK_4 (EGATR84)
.proc FillRowsUp
    push ds
    call SetDataSegment
    mov dh, bh
    sub bh, bh

    ; BX = the lines.
    push ax
    push dx
    mov ax, bx
    mul word [CharacterHeight]
    mov bx, ax
    pop dx
    pop ax
    pop ds
    NextLine:
    call FillLine
    push ds
    call SetDataSegment
    sub di, [Columns]
    pop ds
    dec bx
    jne NextLine
    call ChooseAllPlanes
    ret
.endproc

;; Scrolls a window up in the modes that a CGA or an MDA has too, on whichever adapter is in use.
;; In: AH = the mode, AL = the rows to scroll or 0 to blank the window, BH = the attribute for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones, DS = 0
;; Also: SCROLL_UP (EGATR84)
.proc ScrollTextUp
    mov bl, al                          ; BL = the rows
    call ChooseMemory
    cmp ah, 4
    jb Text
    cmp ah, 7
    je Text
    jmp ScrollCgaUp
    Text:
    push bx
    mov ax, cx
    call FindWindow                     ; AX = the bytes to go up by
    je BlankAllUp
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
    ; Falls into <EndTextScroll>.
.endproc

;; Turns a CGA's picture on again, after <FindWindow> turned it off, and ends the service.
;; Also: N5 (EGATR84)
.proc EndTextScroll
    call SetDataSegment
    cmp byte [DisplayMode], 7
    je Done

    ; In the color modes the register goes to the port.
    mov al, [ModeRegister]
    mov dx, ColorModePort
    out dx, al
    Done:
    jmp ReturnFromDisplay
.endproc

;; Makes the rows to blank all those of the window, for <ScrollTextUp>.
;; In: DH = the window's rows
.proc BlankAllUp
    mov bl, dh
    jmps ScrollTextUp::Blank
.endproc

;; Finds a window's place in the memory, its size, and how far to move. On a CGA in 80 columns, it waits for the
;; vertical retrace and turns the picture off.
;; In: AH and AL = the row and column to start from, BL = the rows to scroll, CH and CL = the window's first row and
;;     column, DH and DL = its last ones, DS = 0, ES = the display's memory
;; Out: zero = set when BL is 0, AX = the bytes that BL's rows are, SI = DI = the address, DH = the window's rows, DL =
;;     its columns, CH = 0, BP = the bytes in a row, DS = ES
;; Also: SCROLL_POSITION (EGATR84)
.proc FindWindow
    test byte [EgaState], WAIT_FOR_RETRACE
    je PictureOff
    push dx
    mov dh, EGA_PORTS
    mov dl, <ColorStatus
    push ax
    WaitForRetrace:
    in al, dx
    test al, 8
    je WaitForRetrace
    mov al, $25                         ; the mode's bits, without the one for a picture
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
    xor ch, ch
    mov bp, [Columns]
    add bp, bp
    mov al, bl
    mul byte [Columns]
    add ax, ax
    push es
    pop ds
    cmp bl, 0
    ret
.endproc

;; Copies a row of a window of text.
;; In: DS:SI = where from, ES:DI = where to, DL = the columns, CH = 0
;; Keeps: AX, BX, DX, SI, DI, BP, DS, ES
;; Also: N10 (EGATR84)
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
;; Also: N11 (EGATR84)
.proc FillRow
    mov cl, dl
    push di
    rep
    stosw
    pop di
    ret
.endproc

;; Scrolls a window down in the text modes. The window is gone over from its last character to its first.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute for the new rows, CH and CL = the first row
;;     and column, DH and DL = the last ones, DS = 0
;; Also: SCROLL_DOWN (EGATR84)
.proc ScrollTextDown
    std
    mov bl, al
    call ChooseMemory
    push bx
    mov ax, dx
    call FindWindow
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
    jmp EndTextScroll
    BlankAll:
    mov bl, dh
    jmps Blank
.endproc

;; Scrolls a window up in modes 4 to 6. The even lines and the odd ones have 8K of the memory each.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the byte for the new rows, CH and CL = the first row and
;;     column, DH and DL = the last ones, DS = 0, ES = the display's memory
;; Also: GRAPHICS_UP (EGATR84)
.proc ScrollCgaUp
    mov bl, al
    mov ax, cx
    call FindCgaPlace
    mov di, ax

    ; DH = the pairs of lines, four in a row. In modes 4 and 5 a character is two bytes wide.
    sub dx, cx
    add dx, $0101
    shl dh, 1
    shl dh, 1
    cmp byte [DisplayMode], 6
    jae HaveWidth
    shl dl, 1
    shl di, 1

    ; BL = the pairs to scroll, SI = where they come from.
    HaveWidth:
    push es
    pop ds
    sub ch, ch
    shl bl, 1
    shl bl, 1
    je BlankAll
    mov al, bl
    mov ah, 80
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
    jmp ReturnFromDisplay
    BlankAll:
    mov bl, dh
    jmps Blank
.endproc

;; Copies an even line and the odd one after it, in modes 4 to 6.
;; In: DS:SI = where from, ES:DI = where to, DL = the bytes, CH = 0
;; Out: SI = $2000 more, at the odd line, DI = the same more
;; Keeps: AX, BX, DX, BP, DS, ES
;; Also: R17 (EGATR84)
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
;; Also: R18 (EGATR84)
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

;; Tells whether the EGA has more than 64K. With 64K, modes 15 and 16 have only two planes, each made of a pair, with
;; the even addresses in one and the odd ones in the other.
;; Out: carry = set when it has more
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MEM_DET (EGATR84)
.proc HasLargeMemory
    push ax
    push ds
    call SetDataSegment
    mov ah, [EgaState]
    and ah, MEMORY_BITS
    pop ds
    pop ax
    je Small
    stc
    ret
    Small:
    clc
    ret
.endproc

;; Goes to <ScrollTextUp>, which is too far for the jump in <ScrollUp>.
;; Also: SC_2 (EGATR84)
.proc ToScrollTextUp
    jmp ScrollTextUp
.endproc

;; Interrupt $10, AH = 6: scrolls a window up.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute or the color for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones
;; Also: AH6 (EGATR84)
.proc ScrollUp
    call CheckLines
    mov ah, [DisplayMode]

    ; Modes 8 to 12 don't exist.
    cmp ah, 7
    jbe ToScrollTextUp
    cmp ah, $0D
    jae ScrollPlanesUp
    jmp ReturnFromDisplay
.endproc

;; Finds how the graphics controllers are to copy: in write mode 1, a byte that is read goes from the four planes to the
;; four planes.
;; In: AH = the mode
;; Out: DX = <PLANES_SEGMENT>, BP = the register and its value for <OutIndexed>
;; Keeps: AX, BX, CX, SI, DI, DS, ES
;; Also: GR_ST_1 (EGATR84)
.proc ChooseCopyMode
    mov dx, PLANES_SEGMENT
    mov bp, GRAPHICS_MODE*256+$11
    cmp ah, $0F
    jb Done
    call HasLargeMemory
    jae Done

    ; Without the bit for odd and even addresses, when a plane isn't half of a pair. Modes 13 and 14 get it although
    ; their values haven't got it.
    mov bp, GRAPHICS_MODE*256+1
    Done:
    ret
.endproc

;; Scrolls a window up in the EGA's own graphics modes. It ends <ScrollUp>.
;; In: AH = the mode, AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the
;;     first row and column, DH and DL = the last ones
;; Also: GRAPHICS_UP_2 (EGATR84)
.proc ScrollPlanesUp
    push dx
    call ChooseCopyMode
    mov es, dx
    pop dx
    mov bl, al
    mov ax, cx
    push bx
    mov bh, [DisplayPage]
    call FindPlanesPlace
    pop bx
    mov di, ax

    ; DH = the rows, DL = the columns.
    sub dx, cx
    add dx, $0101

    ; SI = the rows to scroll further down.
    sub ah, ah
    mov al, bl
    push dx
    mul word [CharacterHeight]
    mul word [Columns]
    mov si, di
    add si, ax
    push es
    pop ds
    pop dx
    or bl, bl
    je BlankAll

    ; CX = the lines to move.
    mov cl, dh
    sub cl, bl
    sub ch, ch
    push ds
    call SetDataSegment
    push ax
    push dx
    mov ax, cx
    mul word [CharacterHeight]
    mov cx, ax
    pop dx
    pop ax
    pop ds
    push dx
    mov ax, bp

    ; The copying goes through the graphics controllers, a byte of all planes at a time.
    mov dh, EGA_PORTS
    mov dl, <GraphicsController
    call OutIndexed
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+$0F
    call OutIndexed
    pop dx
    call CopyLinesUp

    ; Write mode 0 again.
    push dx
    dec bp
    mov ax, bp
    mov dh, EGA_PORTS
    mov dl, <GraphicsController
    call OutIndexed
    pop dx
    Blank:
    call FillRowsDown
    jmp ReturnFromDisplay
    BlankAll:
    mov bl, dh
    jmps Blank
.endproc

;; Goes to <ScrollTextDown>, for the jumps in <ScrollDown>.
;; Also: SC_3 (EGATR84)
.proc ToScrollTextDown
    jmp ScrollTextDown
.endproc

;; Interrupt $10, AH = 7: scrolls a window down. In modes 4 to 6, the PC's own services do it.
;; In: AL = the rows to scroll or 0 to blank the window, BH = the attribute or the color for the new rows, CH and CL =
;;     the first row and column, DH and DL = the last ones
;; Also: AH7 (EGATR84)
.proc ScrollDown
    call CheckLines
    mov ah, [DisplayMode]
    cmp ah, 3
    jbe ToScrollTextDown
    cmp ah, 7
    je ToScrollTextDown
    cmp ah, $0D
    jae ScrollPlanesDown

    ; Modes 8 to 12 don't exist.
    cmp ah, 6
    ja Done
    mov ah, 7
    int $42
    Done:
    jmp ReturnFromDisplay
.endproc

;; Scrolls a window down in the EGA's own graphics modes, from its last byte to its first. It ends <ScrollDown>.
;; In: AH = the mode, AL = the rows to scroll or 0 to blank the window, BH = the color for the new rows, CH and CL = the
;;     first row and column, DH and DL = the last ones
;; Also: GRAPHICS_DN_2 (EGATR84)
.proc ScrollPlanesDown
    std
    mov bl, al
    push dx
    call ChooseCopyMode
    mov es, dx
    pop dx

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

    ; SI = the rows to scroll further up.
    sub ah, ah
    mov al, bl
    push dx
    mul word [CharacterHeight]
    mul word [Columns]
    mov si, di
    sub si, ax
    push es
    pop ds
    pop dx
    or bl, bl
    je BlankAll

    ; CX = the lines to move.
    mov cl, dh
    sub cl, bl
    sub ch, ch
    push ds
    call SetDataSegment
    push ax
    push dx
    mov ax, cx
    mul word [CharacterHeight]
    mov cx, ax
    pop dx
    pop ax
    pop ds
    push dx
    mov ax, bp

    ; The copying goes through the graphics controllers, a byte of all planes at a time.
    mov dh, EGA_PORTS
    mov dl, <GraphicsController
    call OutIndexed
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+$0F
    call OutIndexed
    pop dx
    call CopyLinesDown

    ; Write mode 0 again.
    push dx
    dec bp
    mov ax, bp
    mov dh, EGA_PORTS
    mov dl, <GraphicsController
    call OutIndexed
    pop dx
    Blank:
    call FillRowsUp
    cld
    jmp ReturnFromDisplay
    BlankAll:
    mov bl, dh
    jmps Blank
.endproc
