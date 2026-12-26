; retrocore: style=strict

;; Writing to the display like a terminal, and the light pen.

;; Writes a character at the cursor of the page that shows, and moves the cursor on, to a new line when it has to. The
;; last line's end scrolls the page. <BELL>, <BACKSPACE>, <LINE_FEED> and <CARRIAGE_RETURN> do what they say.
;; In: AL = the character, BL = its color in graphics
;; Also: WRITE_TTY (PCAT86)
.proc WriteTerminal
    push ax
    push ax
    mov ah, 3
    mov bh, [DisplayPage]
    int $10
    pop ax
.if VERSION >= 2
    cmp al, CARRIAGE_RETURN
    jbe GoBack                          ; it may be one that does something
    Write:
    mov ah, $0A
.else
    cmp al, 8
    je GoBack
    cmp al, $0D
    je GoToStart
    cmp al, $0A
    je LineFeed
    cmp al, 7
    je Bell
    mov ah, 10
.endif
    mov cx, 1
    int $10
    inc dl
    cmp dl, [Columns]
    jnz SetCursor
    mov dl, 0
.if VERSION >= 2
    cmp dh, $18
.else
    cmp dh, 24
.endif
    jnz NextLine
    Scroll:
    mov ah, 2
    int $10

    ; The new line gets the attribute of the character at the cursor, on the last line, or 0 in graphics.
    mov al, [DisplayMode]
    cmp al, 4
    jc ReadAttribute
    cmp al, 7
    mov bh, 0                           ; doesn't change the flags
    jne ScrollLine
    ReadAttribute:
    mov ah, 8
    int $10
    mov bh, ah
    ScrollLine:
    mov ax, $0601                       ; one line up
    sub cx, cx
.if VERSION >= 2
    mov dh, $18
.else
    mov dh, 24
.endif
    mov dl, [Columns]
    dec dl
    CallAndReturn:
    int $10
    Return:
    pop ax
    jmp ReturnFromDisplay
    NextLine:
    inc dh
    SetCursor:
    mov ah, 2
    jmps CallAndReturn
    GoBack:
.if VERSION >= 2
    je GoToStart
    cmp al, LINE_FEED
    je LineFeed
    cmp al, 7
    je Bell
    cmp al, 8
    jne Write
    or dl, dl
    je SetCursor                        ; it stays in the first column
    dec dx                              ; DL is not 0, so this is DL - 1
.else
    cmp dl, 0                           ; it stays in the first column
    je SetCursor                        ; it stays in the first column
    dec dl
.endif
    jmps SetCursor
    GoToStart:
    mov dl, 0
    jmps SetCursor
    LineFeed:
.if VERSION >= 2
    cmp dh, $18
.else
    cmp dh, 24
.endif
    jne NextLine
    jmps Scroll
    Bell:
.if VERSION >= 2
    mov cx, 1331                        ; 1,193,182/1,331 = 896 cycles a second
    mov bl, 31                          ; 31/64 of a second
.else
    mov bl, 2                           ; <Beep>'s count: half a second
.endif
    call Beep
    jmps Return
.endproc

;; How many characters the light pen's address is too high, for each mode.
;; Also: V1 (PCAT86)
PenCorrections:
    .byte 3, 3, 5, 5, 3, 3, 3, 4

;; Reads where the light pen is, and readies it for the next time.
;; Out: AH = 1 when it saw the display with its switch on, else 0, and then DH = the row, DL = the column, CH = the row
;;     of dots, BX = the column of dots
;; Also: READ_LPEN (PCAT86)
.proc ReadPen
    mov ah, 0
    mov dx, [CrtcPort]
    add dx, 6
    in al, dx
    test al, 4                          ; 0 when the switch is on
    jz IsOn
    jmp ResetPen
    ;; Also: V6_A (PCAT86)
    IsOn:
    test al, 2
    jnz Triggered
    jmp Return
    Triggered:
    mov ah, 16                          ; registers 16 and 17
    mov dx, [CrtcPort]
    mov al, ah
    out dx, al
    jmps *+2
    inc dx
    in al, dx
    mov ch, al
    dec dx
    inc ah
    mov al, ah
    out dx, al
    inc dx
    jmps *+2
    in al, dx
    mov ah, ch
    mov bl, [DisplayMode]
    sub bh, bh
    cs
    mov bl, [bx+PenCorrections-ROM_BASE]
    sub ax, bx
    mov bx, [PageStart]
    shr bx, 1                           ; in characters
    sub ax, bx
    jns HaveAddress
    sub ax, ax
    HaveAddress:
    mov cl, 3                           ; eight dots
    cmp byte [DisplayMode], 4
    jb Text
    cmp byte [DisplayMode], 7
    je Text

    ; 40 characters of the 6845 are 80 bytes, a pair of dot rows.
    mov dl, 40
    div dl
    mov ch, al
    add ch, ch                          ; an even one, or the odd one after it
    mov bl, ah
    sub bh, bh
    cmp byte [DisplayMode], 6
    jne HaveScale
    mov cl, 4
    shl ah, 1
    HaveScale:
    shl bx, cl
    mov dl, ah
    mov dh, al
.if VERSION >= 2
    shr dh, 2                           ; four pairs in a line
.else
    shr dh, 1                           ; four pairs in a line
    shr dh, 1
.endif
    jmps Found
    Text:
    div byte [Columns]
    mov dh, al
    mov dl, ah
    shl al, cl
    mov ch, al
    mov bl, ah
    xor bh, bh
    shl bx, cl
    Found:
    mov ah, 1
    ResetPen:
    push dx
    mov dx, [CrtcPort]
    add dx, 7                           ; any value does it
    out dx, al
    pop dx
    Return:
    pop bp

    ; The caller's BX, CX and DX are dropped, into DS.
    pop di
    pop si
    pop ds
    pop ds
    pop ds
    pop ds
    pop es
    iret
.endproc
