; retrocore: style=strict

;; The display's services: modes, the cursor, pages, characters and dots.

;; What <DisplayServices> jumps to, by AH. Each gets the caller's AL, BX, CX and DX, the mode in AH, the switches of the
;; display in DI, <BIOS_DATA> in DS and the display's memory in ES. They end at <ReturnFromDisplay>, or by themselves
;; when they have something to give back in a register.
;; Also: M1 (PCTR83)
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

;; Interrupt $10: the display's services. An AH above 15 does nothing. A function that gives something back in a
;; register doesn't keep that one.
;; In: AH = 0 to set a mode, 1 to set the cursor's shape, 2 to move the cursor, 3 to read where it is, 4 to read the
;;     light pen, 5 to show a page, 6 to scroll up, 7 to scroll down, 8 to read a character, 9 to write one with its
;;     attribute, 10 to write one alone, 11 to set colors, 12 to write a dot, 13 to read a dot, 14 to write like a
;;     terminal, 15 to read the mode
;; Keeps: BX, CX, DX, SI, DI, DS, ES
;; Also: VIDEO_IO (PCTR83)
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
    push ax

    ; SI = twice the function.
    mov al, ah
    xor ah, ah
    shl ax, 1
    mov si, ax
    cmp ax, $0020
    jb InRange
    pop ax
    jmp ReturnFromDisplay
    InRange:
.if VERSION = 3
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif

    ; The segment of the display's memory: $B800, or $B000 for the monochrome adapter.
    mov ax, $B800
    mov di, [Equipment]
    and di, $0030
    cmp di, 48
    jne HaveSegment
.if VERSION = 3
    mov ah, $B0
.else
    mov ax, $B000
.endif
    HaveSegment:
    mov es, ax
    pop ax
    mov ah, [DisplayMode]
    cs
    jmp word [si+DisplayFunctions-ROM_BASE]
.if VERSION = 3
    .res $FF0A4-*, $FF
.endif
.endproc

;; The values of the 6845's 16 registers: for modes 0 and 1, for modes 2 and 3, for the graphics modes 4 to 6, and for
;; the monochrome adapter's mode 7. <ModeTableVector> has this table unless a program changes it.
;; Also: VIDEO_PARMS (PCTR83)
ModeTables:
    .byte $38, $28, $2D, $0A, $1F, 6, $19
    .byte $1C, 2, 7, 6, 7
    .byte 0, 0, 0, 0
    .byte $71, $50, $5A, $0A, $1F, 6, $19
    .byte $1C, 2, 7, 6, 7
    .byte 0, 0, 0, 0
    .byte $38, $28, $2D, $0A, $7F, 6, $64
    .byte $70, 2, 1, 6, 7
    .byte 0, 0, 0, 0
    .byte $61, $50, $52, $0F, $19, 6, $19
    .byte $19, 2, $0D, $0B, $0C
    .byte 0, 0, 0, 0

;; The bytes of a page, for each two modes.
;; Also: M5 (PCTR83)
PageLengths:
    .word 2048
    .word 4096
    .word 16384
    .word 16384

;; The characters in a line, for each mode.
;; Also: M6 (PCTR83)
ModeColumns:
    .byte 40, 40, 80, 80, 40, 40, 80, 80

;; What goes into <ColorMode>, or <MonochromeMode>, for each mode: bit 0, 80 columns; 1, graphics; 2, no colors; 3, the
;; display on; 4, 640 dots; 5, the attribute's bit 7 blinks.
;; Also: M7 (PCTR83)
ModeRegisters:
    .byte $2C, $28, $2D, $29, $2A, $2E, $1E, $29

;; Sets the display's mode, and clears its memory. With the monochrome adapter it is always mode 7.
;; In: AL = the mode: 0 and 1, 40 columns; 2 and 3, 80 columns; 4 and 5, 320 by 200 dots; 6, 640 by 200 dots; 7, the
;;     monochrome adapter. Modes 0, 2 and 5 send no color burst
;; Also: SET_MODE (PCTR83)
.proc SetMode
    mov dx, COLOR_CRTC
    mov bl, 0
    cmp di, 48
    jne HaveAdapter
    mov al, 7
.if VERSION = 3
    mov dl, $B4
.else
    mov dx, MONOCHROME_CRTC
.endif
    inc bl
    HaveAdapter:
    mov ah, al
    mov [DisplayMode], al
    mov [CrtcPort], dx
    push ds
    push ax
    push dx

    ; The display off. The monochrome adapter's bit 0 has to stay on.
    add dx, 4
    mov al, bl
    out dx, al
    pop dx
    sub ax, ax
    mov ds, ax
    lds bx, [ModeTableVector]
    pop ax

    ; Find the mode's 16 bytes.
    mov cx, $0010
    cmp ah, 2
    jc HaveTable
    add bx, cx
    cmp ah, 4
    jc HaveTable
    add bx, cx
    cmp ah, 7
    jc HaveTable
    add bx, cx
    HaveTable:
    push ax
    xor ah, ah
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
    cmp ah, 4
    jc Blanks
    cmp ah, 7
    je Monochrome
    xor ax, ax
    jmps Clear
    Monochrome:
.if VERSION = 3
    mov ch, 8                           ; $0800 words
.else
    mov cx, 2048
.endif
    Blanks:
    mov ax, ' '+7*256

    ; The display on, and the mode's columns and page length.
    Clear:
    rep
    stosw
.if VERSION = 3
    ; The display on, and the mode's columns and page length.
    mov word [CursorShape], $0607
.else
    mov word [CursorShape], $0067       ; 6 and 7 are meant, a byte each, as function 3 answers
.endif
    mov al, [DisplayMode]
    xor ah, ah
    mov si, ax
    mov dx, [CrtcPort]
    add dx, 4
    cs
    mov al, [si+ModeRegisters-ROM_BASE]
    out dx, al
    mov [ModeRegister], al
    cs
    mov al, [si+ModeColumns-ROM_BASE]
    xor ah, ah
    mov [Columns], ax
    and si, $000E
    cs
    mov cx, [si+PageLengths-ROM_BASE]
    mov [PageLength], cx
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
;; Also: VIDEO_RETURN (PCTR83)
.proc ReturnFromDisplay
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
;; Also: SET_CTYPE (PCTR83)
.proc SetCursorShape
    mov ah, 10                          ; registers 10 and 11
    mov [CursorShape], cx
    call WriteCrtc
    jmps ReturnFromDisplay
.endproc

;; Writes a word to two registers of the 6845.
;; In: AH = the first register, CH = its value, CL = the value of the next
;; Out: AL = CL, DX = the port of the 6845's data
;; Also: M16 (PCTR83)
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
;; Also: SET_CPOS (PCTR83)
.proc MoveCursor
    mov cl, bh
    xor ch, ch
    shl cx, 1
    mov si, cx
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
;; Also: M18 (PCTR83)
.proc ShowCursorAt
    call FindCharacter
    mov cx, ax
    add cx, [PageStart]
    sar cx, 1                           ; the 6845 counts characters
    mov ah, 14                          ; registers 14 and 15
    call WriteCrtc
    ret
.endproc

.if VERSION <= 2

;; In: BH = the page
;; Out: DH = the row, DL = the column, CX = <CursorShape>
;; Also: READ_CURSOR (PCTR83)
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
.endif

;; In: AL = the page
;; Also: ACT_DISP_PAGE (PCTR83)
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
.if VERSION = 3
    jmps ReturnFromDisplay
.else
    jmp ReturnFromDisplay
.endif
.endproc

.if VERSION = 3

;; In: BH = the page
;; Out: DH = the row, DL = the column, CX = <CursorShape>
;; Also: READ_CURSOR (PCTR83)
.proc ReadCursor
    mov bl, bh
    xor bh, bh
    shl bx, 1
    mov dx, [bx+CursorPositions]
    mov cx, [CursorShape]
    pop di
    pop si
    pop bx
    pop ax                              ; drops the caller's CX and DX
    pop ax
    pop ds
    pop es
    iret
.endproc
.endif

;; In: BH = 0 to set the background's color, or the border's in text, to BL, 0 to 31; else, BL's bit 0 is the palette of
;;     modes 4 and 5: 0 for green, red and brown, 1 for cyan, magenta and white
;; Also: SET_COLOR (PCTR83)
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
;; Also: VIDEO_STATE (PCTR83)
.proc ReadMode
    mov ah, [Columns]
    mov al, [DisplayMode]
    mov bh, [DisplayPage]
    pop di
    pop si
    pop cx                              ; drops the caller's BX
    jmp ReturnFromDisplay::ReturnBx
.endproc

;; In: AH = the row, AL = the column
;; Out: AX = its offset in a page of text
;; Keeps: BX, CX, DX
;; Also: POSITION (PCTR83)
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
;; In: AH = the mode, AL = the number of lines, or 0 to clear the window, CH = its top row, CL = its left column, DH =
;;     its bottom row, DL = its right column, BH = the attribute of the cleared lines
;; Also: SCROLL_UP (PCTR83)
.proc ScrollUp
    mov bl, al
    cmp ah, 4
    jc Text
    cmp ah, 7
    je Text
    jmp ScrollGraphicsUp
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
    DisplayOn:
.if VERSION = 3
    ; <PrepareScroll> turned the color adapter's display off.
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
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
;; Also: SCROLL_POSITION (PCTR83)
.proc PrepareScroll
    cmp byte [DisplayMode], 2
    jb HaveDisplay
    cmp byte [DisplayMode], 3
    ja HaveDisplay
    push dx
    mov dx, ColorStatus
    push ax
    WaitForRetrace:
    in al, dx
    test al, 8
    jz WaitForRetrace
    mov al, $25                         ; 80 columns, and the display off
.if VERSION = 3
    mov dl, $D8                         ; <ColorMode>
.else
    mov dx, ColorMode
.endif
    out dx, al
    pop ax
    pop dx
    HaveDisplay:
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
    cmp bl, 0
    ret
.endproc

;; In: DS:SI = a row, ES:DI = where it goes, DL = the characters, CH = 0
;; Out: CX = 0
;; Also: N10 (PCTR83)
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
;; Also: N11 (PCTR83)
.proc ClearRow
    mov cl, dl
    push di
    rep
    stosw
    pop di
    ret
.endproc

;; Moves lines down in a window of the page that shows, and clears those above.
;; Inherit: <ScrollUp> In
;; Also: SCROLL_DOWN (PCTR83)
.proc ScrollDown
    std                                 ; from the end of each row to its start
    mov bl, al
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

;; In: AH = the mode, BH = the page
;; Out: AL = the character at the cursor, AH = its attribute
;; Also: READ_AC_CURRENT (PCTR83)
.proc ReadCharacter
    cmp ah, 4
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
    push es
    pop ds
    WaitForLine:
    in al, dx
    test al, 1
    jnz WaitForLine
    cli                                 ; nothing may come between
    WaitForRetrace:
    in al, dx
    test al, 1
    jz WaitForRetrace
    lodsw
    jmp ReturnFromDisplay
.endproc

;; In: BH = the page
;; Out: BX = the offset of its cursor in the display's memory, CX = 0
;; Also: FIND_POSITION (PCTR83)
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

;; In: AH = the mode, AL = the character, BL = its attribute, or its color in graphics, BH = the page, CX = how many to
;;     write, from the cursor on
;; Also: WRITE_AC_CURRENT (PCTR83)
.proc WriteWithAttribute
    cmp ah, 4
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
    jmp ReturnFromDisplay
.endproc

;; Writes characters, and leaves the attributes as they are.
;; In: AH = the mode, AL = the character, BL = its color in graphics, BH = the page, CX = how many to write, from the
;;     cursor on
;; Also: WRITE_C_CURRENT (PCTR83)
.proc WriteCharacter
    cmp ah, 4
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
    stosb
.if VERSION = 3
    sti
.endif
    inc di
    loop NextCharacter
    jmp ReturnFromDisplay
.endproc

;; In: DX = the row, CX = the column
;; Out: AL = the dot's color
;; Also: READ_DOT (PCTR83)
.proc ReadDot
    call FindDot
    es
    mov al, [si]
    and al, ah
    shl al, cl                          ; to the byte's top
    mov cl, dh
    rol al, cl                          ; and round to its bottom
    jmp ReturnFromDisplay
.endproc

;; In: DX = the row, CX = the column, AL = the color, and bit 7 to combine it with what is there by an exclusive or
;; Also: WRITE_DOT (PCTR83)
.proc WriteDot
    push ax
    push ax                             ; once for <ReturnFromDisplay>'s caller, and once for bit 7
    call FindDot
    shr al, cl
    and al, ah
    es
    mov cl, [si]
    pop bx                              ; the color again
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
    Combine:
    xor al, cl
    jmps Store
.endproc

;; In: DX = the row, CX = the column, AL = a color
;; Out: SI = the dot's offset, AH = the mask of its bits, CL = how far they are from the top, DH = how many there are,
;;     AL = the color at the top
;; Also: R3 (PCTR83)
.proc FindDot
    push bx
    push ax

    ; 80 bytes for each two rows. The odd ones are 8K further on.
    mov al, 40
    push dx
    and dl, $FE
    mul dl
    pop dx
    test dl, 1
    jz HaveRow
    add ax, $2000
    HaveRow:
    mov si, ax
    pop ax
    mov dx, cx
    mov bx, $02C0                       ; four dots in a byte
    mov cx, $0302
    cmp byte [DisplayMode], 6
    jc HaveMode
    mov bx, $0180                       ; eight dots in a byte
    mov cx, $0703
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
    pop bx
    ret
.endproc
