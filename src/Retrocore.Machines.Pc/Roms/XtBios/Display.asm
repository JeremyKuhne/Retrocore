; retrocore: style=strict

;; The display's services: modes, the cursor, pages, characters and strings.

;; What <DisplayServices> jumps to, by AH. Each gets the caller's AL, BX, CX and DX, the mode in AH, the switches of the
;; display in DI, <BIOS_DATA> in DS and the display's memory in ES, but <WriteString> the caller's ES. They end at
;; <ReturnFromDisplay>, or by themselves when they give something back in BX, CX or DX.
;; Also: M1 (PCAT86)
DisplayFunctions:
    .word SetMode-ROM_BASE
    .word SetCursorShape-ROM_BASE
    .word MoveCursor-ROM_BASE
    .word ReadCursor-ROM_BASE
    .word ReadPen-ROM_BASE
    .word ShowPage-ROM_BASE
    .word ScrollUp-ROM_BASE
    .word ScrollDown-ROM_BASE
    .word ReadCharacter-ROM_BASE
    .word WriteWithAttribute-ROM_BASE
    .word WriteCharacter-ROM_BASE
    .word SetColors-ROM_BASE
    .word WriteDot-ROM_BASE
    .word ReadDot-ROM_BASE
    .word WriteTerminal-ROM_BASE
    .word ReadMode-ROM_BASE
    .word ReturnFromDisplay-ROM_BASE
    .word ReturnFromDisplay-ROM_BASE
    .word ReturnFromDisplay-ROM_BASE
    .word WriteString-ROM_BASE

;; Interrupt $10: the display's services. An AH above 19 does nothing, and neither do 16 to 18.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode, 19 to write a string
;; Keeps: SI, DI, BP, DS, ES
;;
;; BX, CX and DX stay too, except by functions 3, 4 and 15, which give something back in them.
;; Also: VIDEO_IO_1 (PCAT86)
.proc DisplayServices
    sti
    cld
    cmp ah, 20
    jnc DoNothing
    push es
    push ds
    push dx
    push cx
    push bx
    push si
    push di
    push bp

    ; The segment of the display's memory: $B800, or $B000 for the monochrome adapter.
    mov si, $0040
    mov ds, si
    mov si, ax
    mov al, [Equipment]
    and al, $30
    cmp al, 48
    mov di, $B800
    jne HaveSegment
    mov di, $B000
    ;; Also: M3 (PCAT86)
    HaveSegment:
    mov es, di

    ; SI = twice the function.
    mov al, ah
    cbw
    shl ax, 1
    xchg ax, si
    mov ah, [DisplayMode]
    cs
    jmp word [si+DisplayFunctions-ROM_BASE]
    DoNothing:
    iret
.endproc

;; Sets the display's mode, and clears its memory. With the monochrome adapter it is always mode 7. Mode 7 on the color
;; adapter becomes mode 0 when <Equipment> says 40 columns, and else mode 2. Version 1 has these two the wrong way
;; round.
;; In: AL = the mode: 0 and 1, 40 columns; 2 and 3, 80 columns; 4 and 5, 320 by 200 dots; 6, 640 by 200 dots; 7, the
;;     monochrome adapter. Modes 0, 2 and 5 send no color burst
;; Also: SET_MODE (PCAT86)
.proc SetMode
    mov dx, COLOR_CRTC
    mov di, [Equipment]
    and di, $0030
    cmp di, 48
    jne HasColor
    mov al, 7
    mov dl, $B4                         ; <MONOCHROME_CRTC>
    jmps HaveAdapter
    HasColor:
    cmp al, 7
    jb HaveAdapter
    mov al, 0
.if VERSION >= 2
    cmp di, 16
.else
    cmp di, 32
.endif
    je HaveAdapter                      ; 40 columns
    mov al, 2
    HaveAdapter:
    mov [DisplayMode], al
    mov [CrtcPort], dx
    mov byte [LastRow], $18
    push ds
    push ax
    cbw
    mov si, ax
    cs
    mov al, [si+ModeRegisters-ROM_BASE]
    mov [ModeRegister], al
    and al, $37                         ; without the display's bit
    push dx
    add dx, 4

    ; The display off. The monochrome adapter's bit 0 has to stay on.
    out dx, al
    pop dx
    sub bx, bx
    mov ds, bx
    lds bx, [ModeTableVector]
    pop ax
    ; Find the mode's 16 bytes.
    mov cx, 16
    cmp al, 2
    jc HaveTable
    add bx, cx
    cmp al, 4
    jc HaveTable
    add bx, cx
    cmp al, 7
    jc HaveTable
    add bx, cx
    HaveTable:
    push ax

    ; Registers 10 and 11 are the cursor's shape.
    mov ax, [bx+10]
    xchg ah, al
    push ds
    call SetDataSegment
    mov [CursorShape], ax
    pop ds
    xor ah, ah
    ;; Also: M10 (PCAT86)
    NextRegister:
    mov al, ah
    out dx, al
    inc dx
    inc ah
    mov al, [bx]
    out dx, al
    inc bx
    dec dx
    loop NextRegister
    pop ax
    pop ds
    ; The memory, all of it: zeros for graphics, and blanks for text.
    xor di, di
    mov [PageStart], di
    mov byte [DisplayPage], 0
    mov cx, 8192                        ; in words
    cmp al, 4
    jc Blanks
    cmp al, 7
    je Monochrome
    xor ax, ax
    jmps Clear
    Monochrome:
    mov ch, 8                           ; $0800 words
    Blanks:
    mov ax, ' '+7*HIGH
    Clear:
    rep
    stosw

    ; The display on, and the mode's columns and page length.
    mov dx, [CrtcPort]
    add dx, 4
    mov al, [ModeRegister]
    out dx, al
    cs
    mov al, [si+ModeColumns-ROM_BASE]
    cbw
    mov [Columns], ax
    and si, $000E
    cs
    mov ax, [si+PageLengths-ROM_BASE]
    mov [PageLength], ax
    mov cx, 8                           ; every page's cursor to the top left
    mov di, CursorPositions
    push ds
    pop es
    xor ax, ax
    rep
    stosw

    ; The color adapter's color register: the second palette's bits, and white dots in mode 6.
    inc dx
    mov al, $30
    cmp byte [DisplayMode], 6
    jnz HaveColors
    mov al, $3F
    HaveColors:
    out dx, al
    mov [ColorRegister], al
    ; Falls into <ReturnFromDisplay>.
.endproc

;; The end of <DisplayServices>.
;; Also: VIDEO_RETURN (PCAT86)
.proc ReturnFromDisplay
    pop bp
    pop di
    pop si
    pop bx
    ReturnBx:
    pop cx
    pop dx
    pop ds
    pop es
    iret
.endproc

;; In: CH = the cursor's first scan line, CL = the last one
;; Also: SET_CTYPE (PCAT86)
.proc SetCursorShape
    mov ah, 10                          ; registers 10 and 11
    mov [CursorShape], cx
    call WriteCrtc
    jmps ReturnFromDisplay
.endproc

;; Writes a word to two registers of the 6845.
;; In: AH = the first register, CH = its value, CL = the value of the next
;; Out: AL = CL, DX = the port of the 6845's data
;; Also: M16 (PCAT86)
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

;; In: DH = the row, DL = the column, BH = the page
;; Also: SET_CPOS (PCAT86)
.proc MoveCursor
    mov al, bh
    cbw
    shl ax, 1
    xchg ax, si
    mov [si+CursorPositions], dx
    cmp [DisplayPage], bh
    jnz Done
    mov ax, dx
    call ShowCursorAt
    Done:
    jmps ReturnFromDisplay
.endproc

;; Puts the cursor at a place on the page that shows.
;; In: AH = the row, AL = the column
;; Also: M18 (PCAT86)
.proc ShowCursorAt
    call FindCharacter
    mov cx, ax
    add cx, [PageStart]
    sar cx, 1                           ; the 6845 counts characters
    mov ah, 14                          ; registers 14 and 15
    call WriteCrtc
    ret
.endproc

;; In: BH = the page
;; Out: DH = the row, DL = the column, CX = <CursorShape>
;; Also: READ_CURSOR (PCAT86)
.proc ReadCursor
    mov bl, bh
    xor bh, bh
    shl bx, 1
    mov dx, [bx+CursorPositions]
    mov cx, [CursorShape]
    pop bp
    pop di
    pop si
    pop bx
    pop ax
    pop ax
    pop ds
    pop es
    iret
.endproc

;; In: AL = the page
;; Also: ACT_DISP_PAGE (PCAT86)
.proc ShowPage
    mov [DisplayPage], al
    cbw
    push ax
    mul word [PageLength]
    mov [PageStart], ax
    mov cx, ax
    sar cx, 1                           ; the 6845 counts characters
    mov ah, 12                          ; registers 12 and 13
    call WriteCrtc
    pop bx                              ; the page
    shl bx, 1
    mov ax, [bx+CursorPositions]
    call ShowCursorAt
    jmp ReturnFromDisplay
.endproc

;; In: BH = 0 to set the background's color, or the border's in text, to BL, 0 to 31; else, BL's bit 0 is the palette of
;;     modes 4 and 5: 0 for green, red and brown, 1 for cyan, magenta and white
;; Also: SET_COLOR (PCAT86)
.proc SetColors
    mov dx, [CrtcPort]
    add dx, 5                           ; <ColorMode>'s next port
    mov al, [ColorRegister]
    or bh, bh
    jnz SetPalette
    and al, $E0
    and bl, $1F
    or al, bl
    Write:
    out dx, al
    mov [ColorRegister], al
    jmp ReturnFromDisplay
    SetPalette:
    and al, $DF
    shr bl, 1                           ; to the carry
    jnc Write
    or al, $20
    jmps Write
.endproc

;; Out: AL = <DisplayMode>, AH = the characters in a line, BH = <DisplayPage>
;; Also: VIDEO_STATE (PCAT86)
.proc ReadMode
    mov ah, [Columns]
    mov al, [DisplayMode]
    mov bh, [DisplayPage]
    pop bp
    pop di
    pop si
    pop cx                              ; drops the caller's BX
    jmp ReturnFromDisplay::ReturnBx
.endproc

;; In: AH = the row, AL = the column
;; Out: AX = its offset in a page of text
;; Keeps: BX, CX, DX
;; Also: POSITION (PCAT86)
.proc FindCharacter
    push bx
    xchg ax, bx
    mov al, [Columns]
    mul bh
    xor bh, bh
    add ax, bx
    shl ax, 1
    pop bx
    ret
.endproc

;; Moves lines up in a window of the page that shows, and clears those below.
;; In: AH = the mode, AL = the number of lines, or 0 to clear the window, CH = its top row, CL = its left column; DH =
;;     its bottom row, DL = its right column, BH = the attribute of the cleared lines
;; Also: SCROLL_UP (PCAT86)
.proc ScrollUp
    call CheckLineCount
    cmp ah, 4
    jc Text
    cmp ah, 7
    je Text
    jmp ScrollGraphicsUp
    ;; Also: N1 (PCAT86)
    Text:
    push bx
    mov ax, cx
    call PrepareScroll
    jz ClearWindow
    add si, ax                          ; where the first line that stays is
    mov ah, dh                          ; the lines that stay
    sub ah, bl
    NextRow:
    call MoveRow
    add si, bp
    add di, bp
    dec ah
    jnz NextRow
    ClearRows:
    pop ax                              ; the attribute
    mov al, ' '
    NextClear:
    call ClearRow
    add di, bp
    dec bl
    jnz NextClear
    ; <PrepareScroll> turned the color adapter's display off.
    DisplayOn:
    call SetDataSegment
    cmp byte [DisplayMode], 7
    je Done
    mov al, [ModeRegister]
    mov dx, ColorMode
    out dx, al
    Done:
    jmp ReturnFromDisplay
    ClearWindow:
    mov bl, dh
    jmps ClearRows
.endproc

;; Prepares to scroll text. With 80 columns the color adapter would show snow, so the display goes off, at a vertical
;; retrace.
;; In: AX = a corner of the window, its row and its column, CX = the top left one, DX = the bottom right one, BL = the
;;     number of lines
;; Out: DI = where the corner is, SI = the same, AX = the bytes in BL lines, BP = the bytes in a line, DH = the window's
;;     rows, DL = its columns, CH = 0, DS = ES, zero = set when BL is 0
;; Also: SCROLL_POSITION (PCAT86)
.proc PrepareScroll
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
    mov al, [Columns]
    mul bl
    add ax, ax
    push ax
    mov al, [DisplayMode]

    ; With 80 columns the color adapter would show snow while its memory changes.
    push es
    pop ds
    cmp al, 2
    jb HaveDisplay
    cmp al, 3
    ja HaveDisplay
    push dx
    mov dx, ColorStatus
    WaitForRetrace:
    in al, dx
    test al, RETRACE
    jz WaitForRetrace
    mov al, $25                         ; 80 columns, and the display off
    mov dl, $D8
    out dx, al
    pop dx
    HaveDisplay:
    pop ax
    or bl, bl                           ; zero when it clears the window
    ret
.endproc

;; In: DS:SI = a row, ES:DI = where it goes, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N10 (PCAT86)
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
;; Also: N11 (PCAT86)
.proc ClearRow
    mov cl, dl
    push di
    rep
    stosw
    pop di
    ret
.endproc

;; Moves lines down in a window of the page that shows, and clears those above.
;; <ScrollUp> says what it takes.
;; Also: SCROLL_DOWN (PCAT86)
.proc ScrollDown
    std                                 ; from the end of each row to its start
    call CheckLineCount
    cmp ah, 4
    jc Text
    cmp ah, 7
    je Text
    jmp ScrollGraphicsDown
    Text:
    push bx
    mov ax, dx
    call PrepareScroll
    jz ClearWindow
    sub si, ax                          ; where the last line that stays is
    mov ah, dh
    sub ah, bl
    NextRow:
    call MoveRow
    sub si, bp
    sub di, bp
    dec ah
    jnz NextRow
    ClearRows:
    pop ax
    mov al, ' '
    NextClear:
    call ClearRow
    sub di, bp
    dec bl
    jnz NextClear
    jmp ScrollUp::DisplayOn
    ClearWindow:
    mov bl, dh
    jmps ClearRows
.endproc

;; Makes the number of lines to scroll 0, which clears the window, when it is all of the window's lines.
;; In: AL = the number, CH and DH = the window's top and bottom rows
;; Out: BL = the number
;; Keeps: AX
;; Also: TEST_LINE_COUNT (PCAT86)
.proc CheckLineCount
    mov bl, al
    or al, al
    jz Done
    push ax
    mov al, dh
    sub al, ch
    inc al
    cmp al, bl
    pop ax
    jne Done
    sub bl, bl
    ;; Also: BL_SET (PCAT86)
    Done:
    ret
.endproc

;; In: AH = the mode, BH = the page
;; Out: AL = the character at the cursor, AH = its attribute
;; Also: READ_AC_CURRENT (PCAT86)
.proc ReadCharacter
    cmp ah, 4
    jc Text
    cmp ah, 7
    je Text
    jmp ReadGraphicsCharacter
    Text:
    call FindCursor
    mov si, di
    push es
    pop ds
    ; The memory may be read without snow at the start of a horizontal retrace, or in a vertical one.
    or bl, bl
    jnz Read
    WaitForLine:
    sti                                 ; lets an interrupt in
    nop
    cli
    in al, dx
    test al, NO_SNOW
    jnz WaitForLine
    WaitForRetrace:
    in al, dx
    test al, RETRACE+NO_SNOW
    jz WaitForRetrace
    Read:
    lodsw
    jmp ReturnFromDisplay
.endproc

;; In: BH = the page, AH = the mode, AL = a character, BL = its attribute
;; Out: DI = the offset of the page's cursor in the display's memory, BP = the character and its attribute, BX = 0 in
;;     the lower half when the color adapter would show snow, DX = the port of the display's status
;; Also: FIND_POSITION (PCAT86)
.proc FindCursor
    ; The modes 2 and 3 have 80 columns.
    xchg ah, bl
    mov bp, ax
    sub bl, 2
    shr bl, 1
    mov al, bh
    cbw
    mov di, ax
    shl di, 1
    mov dx, [di+CursorPositions]
    jz HavePage
    xor di, di
    NextPage:
    add di, [PageLength]
    dec ax
    jnz NextPage
    HavePage:
    mov al, [Columns]
    mul dh
    xor dh, dh
    add ax, dx
    shl ax, 1
    add di, ax
    mov dx, [CrtcPort]
    add dx, 6
    ret
.endproc

;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;;     write, from the cursor on
;; Also: WRITE_AC_CURRENT (PCAT86)
.proc WriteWithAttribute
    cmp ah, 4
    jc Text
    cmp ah, 7
    je Text
    jmp WriteGraphicsCharacter
    Text:
    call FindCursor
    or bl, bl
    jz WaitForLine
    xchg ax, bp                         ; no snow, so all at once
    rep
    stosw
    jmps Done
    NextCharacter:
    xchg ax, bp

    ; The memory may be written without snow at the start of a horizontal retrace, or in a vertical one.
    WaitForLine:
    sti
    nop
    cli
    in al, dx
    test al, RETRACE
    jnz Write
    test al, NO_SNOW
    jnz WaitForLine
    WaitForRetrace:
    in al, dx
    test al, RETRACE+NO_SNOW
    jz WaitForRetrace
    Write:
    xchg ax, bp
    stosw
    loop NextCharacter
    Done:
    jmp ReturnFromDisplay
.endproc

;; Writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;;     cursor on
;; Also: WRITE_C_CURRENT (PCAT86)
.proc WriteCharacter
    cmp ah, 4
    jc Text
    cmp ah, 7
    je Text
    jmp WriteGraphicsCharacter
    Text:
    call FindCursor
    NextCharacter:
    sti
    or bl, bl
    jnz Write
    cli
    in al, dx
    test al, RETRACE
    jnz Write
    test al, NO_SNOW
    jnz NextCharacter
    WaitForRetrace:
    in al, dx
    test al, RETRACE+NO_SNOW
    jz WaitForRetrace
    Write:
    mov ax, bp
    stosb
    inc di
    loop NextCharacter
    jmp ReturnFromDisplay
.endproc

;; Writes a string, each character as <WriteTerminal> does when it is <BELL>, <BACKSPACE>, <LINE_FEED> or
;; <CARRIAGE_RETURN>, and else with its attribute.
;; In: AL = 0 to leave the cursor, 1 to move it, 2 and 3 as those two when each character has its attribute after it,
;;     ES:BP = the string; CX = its characters; DX = where it goes, row and column; BH = the page; BL = the attribute
;;     for AL = 0 and 1
;; Also: WRITE_STRING (PCAT86)
.proc WriteString
    push bp
    mov bp, sp
    mov es, [bp+16]                     ; the caller's
    pop bp
    cbw
    mov di, ax
    cmp al, 4
    jnb Done
    jcxz Done
    mov si, bx
    mov bl, bh
    xor bh, bh
    xchg si, bx
    shl si, 1
    push word [si+CursorPositions]      ; where the cursor is now
    mov ax, $0200
    int $10
    NextCharacter:
    es
    mov al, [bp+0]
    inc bp
    cmp al, BACKSPACE
    je Control
    cmp al, CARRIAGE_RETURN
    je Control
    cmp al, LINE_FEED
    je Control
    cmp al, BELL
    jne Show
    Control:
    mov ah, $0E
    int $10
    mov dx, [si+CursorPositions]
    jmps MoveCursor
    Show:
    push cx
    push bx
    mov cx, 1
    cmp di, 2
    jb HaveAttribute
    es
    mov bl, [bp+0]
    inc bp
    HaveAttribute:
    mov ah, 9
    int $10
    pop bx
    pop cx
    inc dl
    cmp dl, [Columns]
    jb MoveCursor
    inc dh
    sub dl, dl
    cmp dh, 25
    jb MoveCursor
    mov ax, $0E0A
    int $10                             ; scrolls the page
    dec dh
    MoveCursor:
    mov ax, $0200
    int $10
    loop NextCharacter
    pop dx
    xchg ax, di
    test al, 1                          ; the cursor was to move
    jnz Done
    mov ax, $0200
    int $10
    Done:
    jmp ReturnFromDisplay
.endproc
