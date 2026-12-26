; retrocore: style=strict

;; The display's services: modes, the cursor, pages, characters and strings.

;; What <DisplayServices> jumps to, by AH. Each gets the caller's AL, BX, CX and DX, the mode in AH, the switches of the
;; display in DI, <BIOS_DATA> in DS and the display's memory in ES. They end at <ReturnFromDisplay>, or by themselves
;; when they give something back in BX, CX or DX.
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
    push es
    push ds
    push dx
    push cx
    push bx
    push si
    push di
    push bp
.if VERSION >= 2
    ; The segment of the display's memory: $B800, or $B000 for the monochrome adapter.
    call SetDataSegment
    mov si, $B800
    mov di, [Equipment]
    and di, $0030
    cmp di, 48
    jne InRange
    mov si, $B000
.else
    push ax

    ; SI = twice the function.
    mov al, ah
    xor ah, ah
    shl ax, 1
    mov si, ax
    cmp ax, $0028
    jb InRange
    pop ax
    jmp ReturnFromDisplay
.endif
    ;; Also: M2 (PCAT86)
    InRange:
.if VERSION >= 2
    cmp ah, $13                         ; a string is at the caller's ES:BP
    je HaveSegment
    mov es, si
.else
    ; The segment of the display's memory: $B800, or $B000 for the monochrome adapter.
    call SetDataSegment

    ; The segment of the display's memory: $B800, or $B000 for the monochrome adapter.
    mov ax, $B800
    mov di, [Equipment]
    and di, $0030
    cmp di, 48
    jne HaveSegment
    mov ah, $B0
.endif
    ;; Also: M3 (PCAT86)
    HaveSegment:
.if VERSION >= 2
    ; SI = twice the function.
    mov si, ax
    shr si, 8
    shl si, 1
    cmp si, 40
    jnb DoNothing
.else
    mov es, ax
    pop ax
    cmp ah, $13                         ; a string is at the caller's ES:BP
    jne HaveFunction                    ; a string is at the caller's ES:BP
    push bp
    mov bp, sp
    mov es, [bp+16]
    pop bp
    HaveFunction:
.endif
    mov ah, [DisplayMode]
    cs
    jmp word [si+DisplayFunctions-ROM_BASE]
.if VERSION >= 2
    DoNothing:
    jmp ReturnFromDisplay
.endif
.endproc

;; Sets the display's mode, and clears its memory. With the monochrome adapter it is always mode 7. In the version of
;; November 15, 1985 mode 7 on the color adapter becomes mode 2, or mode 0 when <Equipment> says 40 columns.
;; In: AL = the mode: 0 and 1, 40 columns; 2 and 3, 80 columns; 4 and 5, 320 by 200 dots; 6, 640 by 200 dots; 7, the
;;     monochrome adapter. Modes 0, 2 and 5 send no color burst
;; Also: SET_MODE (PCAT86)
.proc SetMode
    mov dx, COLOR_CRTC
.if VERSION = 3
    mov di, [Equipment]
    and di, $0030
    cmp di, 48
    jne HasColor
.endif
.if VERSION = 1
    mov bl, 0
.endif
.if VERSION <= 2
    cmp di, 48
    jne HaveAdapter
.endif
    mov al, 7
.if VERSION >= 2
    mov dl, $B4                         ; <MONOCHROME_CRTC>
.endif
.if VERSION = 3
    jmps HaveAdapter
    HasColor:
    cmp al, 7
    jb HaveAdapter
    mov al, 0
    cmp di, 32
    je HaveAdapter                      ; 40 columns
    mov al, 2
.endif
.if VERSION = 1
    mov dx, MONOCHROME_CRTC
    inc bl
.endif
    HaveAdapter:
.if VERSION = 1
    mov ah, al
.endif
    mov [DisplayMode], al
    mov [CrtcPort], dx
.if VERSION >= 2
    mov byte [LastRow], $18
.endif
    push ds
    push ax
.if VERSION >= 2
    cbw
    mov si, ax
    cs
    mov al, [si+ModeRegisters-ROM_BASE]
    mov [ModeRegister], al
    and al, $37                         ; without the display's bit, and the one for blinking
.endif
    push dx
    add dx, 4
.if VERSION = 1
    ; The display off. The monochrome adapter's bit 0 has to stay on.
    mov al, bl
.endif

    ; The display off. The monochrome adapter's bit 0 has to stay on.
    out dx, al
    pop dx
.if VERSION >= 2
    sub bx, bx
    mov ds, bx
.else
    sub ax, ax
    mov ds, ax
.endif
    lds bx, [ModeTableVector]
    pop ax
.if VERSION >= 2
    ; Find the mode's 16 bytes.
    mov cx, 16
    cmp al, 2
.else
    ; Find the mode's 16 bytes.
    mov cx, $0010
    cmp ah, 2
.endif
    jc HaveTable
    add bx, cx
.if VERSION >= 2
    cmp al, 4
.else
    cmp ah, 4
.endif
    jc HaveTable
    add bx, cx
.if VERSION >= 2
    cmp al, 7
.else
    cmp ah, 7
.endif
    jc HaveTable
    add bx, cx
    HaveTable:
    push ax
.if VERSION = 1
    ; Registers 10 and 11 are the cursor's shape.
    push es
    xor ax, ax
    mov es, ax
.endif

    ; Registers 10 and 11 are the cursor's shape.
    mov ax, [bx+10]
    xchg ah, al
.if VERSION >= 2
    push ds
    call SetDataSegment
    mov [CursorShape], ax
    pop ds
.else
    es
    mov [$0460], ax
    pop es
.endif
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
.if VERSION >= 2
    cmp al, 4
    jc Blanks
    cmp al, 7
.else
    cmp ah, 4
    jc Blanks
    cmp ah, 7
.endif
    je Monochrome
    xor ax, ax
    jmps Clear
    Monochrome:
    mov ch, 8                           ; $0800 words
    Blanks:
.if VERSION >= 2
    mov ax, ' '+7*HIGH
.else
    mov ax, ' '+7*256
.endif
    Clear:
    rep
    stosw
.if VERSION = 1
    ; The display on, and the mode's columns and page length.
    mov al, [DisplayMode]
    xor ah, ah
    mov si, ax
.endif

    ; The display on, and the mode's columns and page length.
    mov dx, [CrtcPort]
    add dx, 4
.if VERSION >= 2
    mov al, [ModeRegister]
    out dx, al
.endif
.if VERSION = 1 || VERSION = 3
    cs
.endif
.if VERSION = 1
    mov al, [si+ModeRegisters-ROM_BASE]
    out dx, al
    mov [ModeRegister], al
.endif
.if VERSION <= 2
    cs
.endif
    mov al, [si+ModeColumns-ROM_BASE]
.if VERSION >= 2
    cbw
.else
    xor ah, ah
.endif
    mov [Columns], ax
    and si, $000E
    cs
.if VERSION >= 2
    mov ax, [si+PageLengths-ROM_BASE]
    mov [PageLength], ax
.else
    mov cx, [si+PageLengths-ROM_BASE]
    mov [PageLength], cx
.endif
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
    jmps *+2
    mov al, ch
    out dx, al
    dec dx
.if VERSION = 1
    jmps *+2
.endif
    mov al, ah
    inc al
    out dx, al
    inc dx
    jmps *+2
    mov al, cl
    out dx, al
    ret
.endproc

;; In: DH = the row, DL = the column, BH = the page
;; Also: SET_CPOS (PCAT86)
.proc MoveCursor
.if VERSION >= 2
    mov al, bh
    cbw
    shl ax, 1
    xchg ax, si
.else
    mov cl, bh
    xor ch, ch
    shl cx, 1
    mov si, cx
.endif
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
    mov cx, [PageLength]
    cbw
    push ax
    mul cx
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
    mov bx, ax
    mov al, ah
    mul byte [Columns]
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
.if VERSION >= 2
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
    push ax
    mov al, [DisplayMode]

    ; With 80 columns the color adapter would show snow while its memory changes.
    push es
    pop ds
    cmp al, 2
    jb HaveDisplay
    cmp al, 3
.else
    ; With 80 columns the color adapter would show snow while its memory changes.
    cmp byte [DisplayMode], 2
    jb HaveDisplay
    cmp byte [DisplayMode], 3
.endif
    ja HaveDisplay
    push dx
    mov dx, ColorStatus
.if VERSION = 1
    push ax
.endif
    WaitForRetrace:
    in al, dx
.if VERSION >= 2
    test al, RETRACE
.else
    test al, 8
.endif
    jz WaitForRetrace
    mov al, $25                         ; 80 columns, and the display off
.if VERSION >= 2
    mov dl, $D8
    out dx, al
.else
    mov dx, ColorMode
    out dx, al
    pop ax
.endif
    pop dx
    HaveDisplay:
.if VERSION >= 2
    pop ax
    or bl, bl                           ; zero when it clears the window
.else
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

    ; With 80 columns the color adapter would show snow while its memory changes.
    push es
    pop ds
    cmp bl, 0
.endif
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
.if VERSION = 3
    jc Text
    cmp ah, 7
    je Text
    jmp ReadGraphicsCharacter
    Text:
.endif
.if VERSION = 2
    jc Text
    cmp ah, 7
    je Text
    jmp ReadGraphicsCharacter
    Text:
.endif
.if VERSION >= 2
    call FindCursor
    mov si, di
.else
    jc Text
    cmp ah, 7
    je Text
    jmp ReadGraphicsCharacter
    Text:
    call FindCursor
    mov si, bx

    ; The memory may be read without snow at the start of a horizontal retrace.
    mov dx, [CrtcPort]
    add dx, 6
.endif
    push es
    pop ds
.if VERSION >= 2
    ; The memory may be read without snow at the start of a horizontal retrace, or in a vertical one.
    or bl, bl
.endif
.if VERSION = 3
    jnz Read
    WaitForLine:
.endif
.if VERSION = 2
    jnz Read
    WaitForLine:
.endif
.if VERSION >= 2
    sti                                 ; lets an interrupt in
    nop
    cli
    in al, dx
    test al, NO_SNOW
.endif
.if VERSION = 3
    jnz WaitForLine
    WaitForRetrace:
.endif
.if VERSION = 2
    jnz WaitForLine
    WaitForRetrace:
.endif
.if VERSION >= 2
    in al, dx
    test al, RETRACE+NO_SNOW
.endif
.if VERSION = 3
    jz WaitForRetrace
    Read:
.endif
.if VERSION = 2
    jz WaitForRetrace
    Read:
.endif
.if VERSION = 1
    WaitForLine:
    in al, dx
    test al, 1
    jnz WaitForLine
    cli
    WaitForRetrace:
    in al, dx
    test al, 1
    jz WaitForRetrace
.endif
    lodsw
    jmp ReturnFromDisplay
.endproc

;; In: BH = the page, in the versions of 1985 also AH = the mode, AL = a character, BL = its attribute
;; Out: in the versions of 1985 DI = the offset of the page's cursor in the display's memory, BP = the character and its
;;     attribute, BX = 0 in the lower half when the color adapter would show snow, DX = the port of the display's
;;     status; in the one of 1984 BX = the offset, CX = 0
;; Also: FIND_POSITION (PCAT86)
.proc FindCursor
.if VERSION >= 2
    ; The modes 2 and 3 have 80 columns.
    xchg ah, bl
    mov bp, ax
    sub bl, 2
    shr bl, 1
    mov si, bx
    mov bl, bh
    xor bh, bh
    mov di, bx
    shl di, 1
    mov ax, [di+CursorPositions]
    jz HavePage
    xor di, di
    NextPage:
    add di, [PageLength]
    dec bx
    jnz NextPage
    HavePage:
    call FindCharacter
    add di, ax
    mov dx, [CrtcPort]
    add dx, 6
    mov bx, si
.else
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
.endif
    ret
.endproc

;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;;     write, from the cursor on
;; Also: WRITE_AC_CURRENT (PCAT86)
.proc WriteWithAttribute
    cmp ah, 4
.if VERSION >= 2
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
.else
    jc Text
    cmp ah, 7
    je Text
    jmp WriteGraphicsCharacter
    Text:
    mov ah, bl
    push ax
    push cx
    call FindCursor
    mov di, bx
    pop cx
    pop bx                              ; the character, and its attribute

    ; The memory may be written without snow at the start of a horizontal retrace.
    NextCharacter:
    mov dx, [CrtcPort]
    add dx, 6
    WaitForLine:
    in al, dx
    test al, 1
    jnz WaitForLine
    cli
    WaitForRetrace:
    in al, dx
    test al, 1
    jz WaitForRetrace
    mov ax, bx
    stosw
    sti
    loop NextCharacter
.endif
    jmp ReturnFromDisplay
.endproc

;; Writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;;     cursor on
;; Also: WRITE_C_CURRENT (PCAT86)
.proc WriteCharacter
    cmp ah, 4
.if VERSION >= 2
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
.else
    jc Text
    cmp ah, 7
    je Text
    jmp WriteGraphicsCharacter
    Text:
    push ax
    push cx
    call FindCursor
    mov di, bx
    pop cx
    pop bx

    ; The memory may be written without snow at the start of a horizontal retrace.
    NextCharacter:
    mov dx, [CrtcPort]
    add dx, 6
    WaitForLine:
    in al, dx
    test al, 1
    jnz WaitForLine
    cli
    WaitForRetrace:
    in al, dx
    test al, 1
    jz WaitForRetrace
    mov al, bl
    sti
.endif
    stosb
    inc di
.if VERSION >= 2
    loop NextCharacter
.else
    loop NextCharacter
.endif
    jmp ReturnFromDisplay
.endproc

;; Writes a string, each character as <WriteTerminal> does when it is <BELL>, <BACKSPACE>, <LINE_FEED> or
;; <CARRIAGE_RETURN>, and else with its attribute.
;; In: AL = 0 to leave the cursor, 1 to move it, 2 and 3 as those two when each character has its attribute after it,
;;     ES:BP = the string; CX = its characters; DX = where it goes, row and column; BH = the page; BL = the attribute
;;     for AL = 0 and 1
;; Also: WRITE_STRING (PCAT86)
.proc WriteString
    cmp al, 4
.if VERSION >= 2
    jnb Done
    jcxz Done
    mov si, bx
    shr si, 8
    shl si, 1
    push word [si+CursorPositions]      ; where the cursor is now
.else
    jb HaveMode
    jmp Done
    HaveMode:
    or cx, cx
    jnz HaveString
    jmp Done
    HaveString:
    push bx
    mov bl, bh
    xor bh, bh
    shl bx, 1
    mov si, [bx+CursorPositions]
    pop bx
    push si                             ; where the cursor is now
.endif
    push ax
    mov ax, $0200
    int $10
    pop ax
.if VERSION >= 2
    NextCharacter:
.else
    ;; Also: WRITE_CHAR (PCAT84)
    NextCharacter:
.endif
    push cx
    push bx
    push ax
.if VERSION = 1
    push es
.endif
    xchg ah, al
    es
    mov al, [bp+0]
    inc bp
    cmp al, 8
.if VERSION >= 2
    je Control
    cmp al, CARRIAGE_RETURN
    je Control
    cmp al, LINE_FEED
    je Control
    cmp al, 7
    jne Show
    Control:
    mov ah, $0E
    int $10
    mov dx, [si+CursorPositions]
.else
    je Control
    cmp al, $0D
    je Control
    cmp al, $0A
    je Control
    cmp al, 7
    jne Show
    ;; Also: DO_TTY (PCAT84)
    Control:
    mov ah, 14
    int $10
    mov bl, bh
    shl bh, 1
    mov dx, [bx+CursorPositions]
    pop es
.endif
    pop ax
    pop bx
    pop cx
.if VERSION >= 2
    jmps MoveCursor
    Show:
.else
    jmps MoveCursor
    nop
    ;; Also: GET_ATTRIBUTE (PCAT84)
    Show:
.endif
    mov cx, 1
    cmp ah, 2
.if VERSION >= 2
    jb HaveAttribute
.else
    jb HaveAttribute
.endif
    es
    mov bl, [bp+0]
    inc bp
.if VERSION >= 2
    HaveAttribute:
.else
    ;; Also: GOT_IT (PCAT84)
    HaveAttribute:
.endif
    mov ah, 9
    int $10
.if VERSION = 1
    pop es
.endif
    pop ax
    pop bx
    pop cx
    inc dl
    cmp dl, [Columns]
.if VERSION >= 2
    jb MoveCursor
.else
    jb MoveCursor
.endif
    inc dh
    sub dl, dl
    cmp dh, 25
.if VERSION >= 2
    jb MoveCursor
.else
    jb MoveCursor
    push es
.endif
    push ax
    mov ax, $0E0A
    int $10                             ; scrolls the page
    dec dh
    pop ax
.if VERSION >= 2
    MoveCursor:
.else
    pop es
    ;; Also: ROWS_SET (PCAT84)
    MoveCursor:
.endif
    push ax
    mov ax, $0200
    int $10
    pop ax
.if VERSION >= 2
    loop NextCharacter
    pop dx
    test al, 1                          ; the cursor was to move
    jnz Done
.else
    loop NextCharacter
    pop dx
    cmp al, 1
    je Done
    cmp al, 3
    je Done
.endif
    mov ax, $0200
    int $10
.if VERSION >= 2
    Done:
.else
    ;; Also: DONE (PCAT86)
    Done:
.endif
    jmp ReturnFromDisplay
.endproc
