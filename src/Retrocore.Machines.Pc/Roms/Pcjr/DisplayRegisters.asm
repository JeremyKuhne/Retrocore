; retrocore: style=strict

;; The display's cursor, pages, colors and scrolling.

;; Function 1: sets the cursor's first and last scan line. In the graphics modes the cursor stays off.
;; In: CH = the first line, in bits 0 to 4, CL = the last one
;; Also: SET_CTYPE (PCJR83)
.proc SetCursorShape
    cmp ah, 4
    jc HaveShape
    or ch, $20                          ; bit 5 turns the 6845's cursor off
    HaveShape:
    mov ah, 10
    mov [CursorShape], cx
    call WriteCrtc
    jmp ReturnFromDisplay
.endproc

;; Writes a word to two of the 6845's registers.
;; In: AH = the first register's number, CX = the word, with the high byte for the first
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
;; Also: C23 (PCJR83)
.proc WriteCrtc
    mov dx, [CrtcPort]
    mov al, ah
    out dx, al
    inc dx
    mov al, ch
    out dx, al
    dec dx
    mov al, ah
    inc al
    out dx, al
    inc dx
    mov al, cl
    out dx, al
    ret
.endproc

;; Function 2: moves the cursor of a page.
;; In: BH = the page, DH = the row, DL = the column
;; Also: SET_CPOS (PCJR83)
.proc MoveCursor
    mov cl, bh
    xor ch, ch
    shl cx, 1
    mov si, cx
    mov [si+CursorPositions], dx
    cmp [DisplayPage], bh
    jnz Done
    mov ax, dx
    call PlaceCursor
    Done:
    jmp ReturnFromDisplay
.endproc

;; Puts the cursor that shows at a place on the shown page.
;; In: AH = the row, AL = the column
;; Also: C25 (PCJR83)
.proc PlaceCursor
    call FindCharacter
    mov cx, ax
    add cx, [PageStart]
    sar cx, 1
    mov ah, 14
    call WriteCrtc
    ret
.endproc

;; Function 5: shows a page, or with bit 7 of AL reads and sets which 16K the 6845 shows and the CPU sees at $B8000.
;; In: AL = the page; $80 to read the 16K parts, $81 to set the CPU's, $82 to set the 6845's, $83 to set both; BL = the
;; CPU's part, BH = the 6845's
;; Out: BL = the CPU's part, BH = the 6845's, when bit 7 of AL is set
;; Also: ACT_DISP_PAGE (PCJR83)
.proc ShowPage
    test al, $80
    jnz SetScreenParts
    mov [DisplayPage], al
    mov cx, [PageLength]
    cbw
    push ax
    mul cx
    mov [PageStart], ax
    mov cx, ax
    sar cx, 1
    mov ah, 12
    call WriteCrtc
    pop bx
    shl bx, 1
    mov ax, [bx+CursorPositions]
    call PlaceCursor
    jmp ReturnFromDisplay
.endproc

;; The part of <ShowPage> for the 16K parts.
;; Also: SET_CRTCPU (PCJR83)
.proc SetScreenParts
    mov ah, al

    ; The change comes in the vertical retrace, so that no torn picture shows.
    mov dx, DisplayControl
    WaitForRetrace:
    in al, dx
    and al, 8
    jz WaitForRetrace
    mov dx, PageRegister
    mov al, [PageRegisterValue]
    cmp ah, $80
    jz ReturnParts
    cmp ah, $84
    jnc ReturnParts
    test ah, 1
    jz CheckShown
    shl bl, 1
    shl bl, 1
    shl bl, 1
    and al, <(~SEEN_PAGES)
    and bl, SEEN_PAGES
    or al, bl
    CheckShown:
    test ah, 2
    jz Write
    and al, <(~SHOWN_PAGES)
    and bh, SHOWN_PAGES
    or al, bh
    Write:
    out dx, al
    mov [PageRegisterValue], al
    ReturnParts:
    mov bl, al
    and bl, SEEN_PAGES
    sar bl, 1
    sar bl, 1
    sar bl, 1
    mov bh, al
    and bh, SHOWN_PAGES
    pop di
    pop si
    pop ax                              ; the caller's BX, which has the answer now
    jmp ReturnFromDisplay::KeepResult
.endproc

;; Function 3: reads the cursor of a page. After <SetMode> its scan lines come the other way around, until function 1
;; sets them.
;; In: BH = the page
;; Out: DH = the row, DL = the column, CH = its first scan line, CL = its last one
;; Also: READ_CURSOR (PCJR83)
.proc ReadCursor
    mov bl, bh
    xor bh, bh
    shl bx, 1
    mov dx, [bx+CursorPositions]
    mov cx, [CursorShape]
    pop di
    pop si
    pop bx
    pop ax
    pop ax
    pop ds
    pop es
    iret
.endproc

;; Function 11: sets the border and the background, or the palette of a mode with fewer colors.
;; In: BH = 0 for the background, or only the border in the text modes, else for the palette, BL = the color, or bit 0 =
;; the palette
;; Also: SET_COLOR (PCJR83)
.proc SetColors
    mov dx, DisplayControl
    WaitForRetrace:
    in al, dx
    test al, 8
    jz WaitForRetrace
    or bh, bh
    jnz SetPalette
    cmp byte [DisplayMode], 4
    jc SetBorder
    mov al, $10
    out dx, al
    mov al, bl
    out dx, al
    SetBorder:
    mov al, 2
    out dx, al
    mov al, bl
    out dx, al
    mov [ColorRegister], al
    jmp ReturnFromDisplay
    SetPalette:
    mov al, [DisplayMode]
    mov cx, TwoColorPalettes-ROM_BASE
    cmp al, 6
    je HaveTable
    cmp al, 4
    je FourColors
    cmp al, 5
    je FourColors
    cmp al, $0A
    jne AllColors
    FourColors:
    mov cx, GreenPalette-ROM_BASE
    HaveTable:
    ror bl, 1
    jnc HavePalette
    add cx, 4
    HavePalette:
    mov bx, cx
    inc bx                              ; the background stays
    mov cx, 3
    mov ah, $11
    NextColor:
    mov al, ah
    out dx, al
    cs
    mov al, [bx]
    out dx, al
    inc ah
    inc bx
    loop NextColor
    jmps Done

    ; 16 colors: each register but the first gets its own number.
    AllColors:
    mov ah, $11
    mov cx, 15
    NextOwnColor:
    mov al, ah
    out dx, al
    out dx, al
    inc ah
    loop NextOwnColor
    Done:
    xor al, al                          ; register 0, so that the picture shows again
    out dx, al
    jmp ReturnFromDisplay
.endproc

;; Function 15: reads the display's mode.
;; Out: AL = the mode, AH = the characters in a line, BH = the page that shows
;; Also: VIDEO_STATE (PCJR83)
.proc ReadMode
    mov ah, [Columns]
    mov al, [DisplayMode]
    mov bh, [DisplayPage]
    pop di
    pop si
    pop cx
    jmp ReturnFromDisplay::KeepResult
.endproc

;; In: AH = the row, AL = the column
;; Out: AX = its offset in a page of text
;; Keeps: BX, CX, DX
;; Also: POSITION (PCJR83)
.proc FindCharacter
    push bx
    mov bx, ax
    mov al, ah
    mul byte [Columns]
    xor bh, bh
    add ax, bx
    shl ax, 1
    pop bx
    ret
.endproc

;; Function 6: scrolls a window up.
;; In: AL = the rows, or 0 to clear it, CH = the top row, CL = the left column, DH = the bottom row, DL = the right
;; column, BH = the new rows' attribute
;; Also: SCROLL_UP (PCJR83)
.proc ScrollUp
    mov bl, al
    cmp ah, 4
    jc Text
    jmp ScrollGraphicsUp
    Text:
    push bx
    mov ax, cx
    call SetUpScroll
    jz WholeWindow
    add si, ax
    mov ah, dh
    sub ah, bl
    NextRow:
    call MoveRow
    add si, bp
    add di, bp
    dec ah
    jnz NextRow
    FillRows:
    pop ax
    mov al, ' '
    NextClear:
    call ClearRow
    add di, bp
    dec bl
    jnz NextClear
    Done:
    jmp ReturnFromDisplay
    WholeWindow:
    mov bl, dh
    jmps FillRows
.endproc

;; Finds what a scroll moves.
;; In: AX = the window's corner that the scroll begins at, BL = the rows to scroll, CX = the upper left corner, DX = the
;; lower right one
;; Out: zero = set to clear all of the window, SI = where it moves from, DI = where to, DH = the rows, DL = the columns,
;; BP = the bytes in a whole row, AX = the bytes that it moves by
;; Also: SCROLL_POSITION (PCJR83)
.proc SetUpScroll
    call FindCharacter
    add ax, [PageStart]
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
    or bl, bl
    ret
.endproc

;; In: DS:SI = a row, ES:DI = where it goes, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: C45 (PCJR83)
.proc MoveRow
    mov cl, dl
    push si
    push di
    rep
    movsw
    pop di
    pop si
    ret
.endproc

;; In: ES:DI = the row, AX = the blank and its attribute, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: C46 (PCJR83)
.proc ClearRow
    mov cl, dl
    push di
    rep
    stosw
    pop di
    ret
.endproc

;; Function 7: scrolls a window down.
;; In: AL = the rows, or 0 to clear it, CH = the top row, CL = the left column, DH = the bottom row, DL = the right
;; column, BH = the new rows' attribute
;; Also: SCROLL_DOWN (PCJR83)
.proc ScrollDown
    std
    mov bl, al
    cmp ah, 4
    jc Text
    jmp ScrollGraphicsDown
    Text:
    push bx
    mov ax, dx
    call SetUpScroll
    jz WholeWindow
    sub si, ax
    mov ah, dh
    sub ah, bl
    NextRow:
    call MoveRow
    sub si, bp
    sub di, bp
    dec ah
    jnz NextRow
    FillRows:
    pop ax
    mov al, ' '
    NextClear:
    call ClearRow
    sub di, bp
    dec bl
    jnz NextClear
    jmps ScrollUp::Done
    WholeWindow:
    mov bl, dh
    jmps FillRows
.endproc

;; Reads 256 addresses, two apart, which refreshes all of the memory.
;; In: DS = the segment
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: MODE_ALIVE (PCJR83)
.proc ReadAllMemory
    push ax
    push si
    push cx
    xor si, si
    mov cx, 256
    NextRead:
    lodsb
    inc si
    loop NextRead
    pop cx
    pop si
    pop ax
    ret
.endproc

;; Function 16: sets the colors that the 16 colors show, and the border.
;; In: AL = 0 to set one color, 1 to set the border, 2 to set all, BL = the color, 0 to 15, BH = what it shows, DS:DX =
;; 17 bytes for function 2: the 16 colors and the border. IBM's manual says ES:DX.
;; Also: SET_PALLETTE (PCJR83)
.proc SetPaletteRegisters
    push ax

    ; The segment is the caller's DS, as the interrupt saved it. The caller's ES is the word after it.
    mov si, sp
    ss
    mov ax, [si+12]
    mov es, ax
    mov si, dx
    mov dx, DisplayControl
    WaitForEnd:
    in al, dx
    and al, 8
    jnz WaitForEnd
    WaitForRetrace:
    in al, dx
    and al, 8
    jz WaitForRetrace
    pop ax
    or al, al
    jz SetOne
    cmp al, 2
    je SetAll
    cmp al, 1
    jne Done
    mov al, 2
    jmps Write
    SetOne:
    mov al, bl
    and al, $0F
    or al, $10
    Write:
    out dx, al
    mov al, bh
    out dx, al
    xor al, al
    out dx, al
    jmps Done
    SetAll:
    mov ah, $10
    NextColor:
    mov al, ah
    out dx, al
    es
    mov al, [si]
    out dx, al
    inc si
    inc ah
    cmp ah, $20
    jb NextColor
    mov al, 2
    out dx, al
    es
    mov al, [si]
    out dx, al
    Done:
    jmp ReturnFromDisplay
.endproc
