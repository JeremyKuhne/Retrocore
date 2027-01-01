; retrocore: style=strict

;; Writing to the display like a terminal, and the light pen.

;; Writes a character at the cursor of the page that shows, and moves the cursor on, to a new line when it has to. The
;; last line's end scrolls the page. <BELL>, <BACKSPACE>, <LINE_FEED> and <CARRIAGE_RETURN> do what they say.
;; In: AL = the character, BL = its color in graphics, BH = the page that shows, in the 1981 versions, which take the
;;     cursor's place from page BH
;; Also: WRITE_TTY (PCTR83)
.proc WriteTerminal
    push ax
    push ax
    mov ah, 3
.if VERSION >= 3
    mov bh, [DisplayPage]
.endif
    int $10
    pop ax
    cmp al, 8
    je GoBack
    cmp al, $0D
    je GoToStart
    cmp al, $0A
    je LineFeed
    cmp al, 7
    je Bell
.if VERSION <= 2
    mov bh, [DisplayPage]
.endif
    mov ah, 10
    mov cx, 1
    int $10
    inc dl
    cmp dl, [Columns]
    jnz SetCursor
    mov dl, 0
    cmp dh, 24
    jnz NextLine
    Scroll:
    mov ah, 2
.if VERSION <= 2
    mov bh, 0                           ; so the cursor and the attribute are right for page 0 alone
.endif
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
    mov ax, $0601
.if VERSION >= 3
    sub cx, cx
.else
    mov cx, 0
.endif
    mov dh, 24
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
    cmp dl, 0                           ; it stays in the first column
    je SetCursor
    dec dl
    jmps SetCursor
    GoToStart:
    mov dl, 0
    jmps SetCursor
    LineFeed:
    cmp dh, 24
    jne NextLine
    jmps Scroll
    Bell:
    mov bl, 2                           ; half a second
    call Beep
    jmps Return
.endproc

;; How many characters the light pen's address is too high, for each mode.
;; Also: V1 (PCTR83)
PenCorrections:
    .byte 3, 3, 5, 5, 3, 3, 3, 4

;; Reads where the light pen is, and readies it for the next time.
;; Out: AH = 1 when it saw the display with its switch on, else 0; and then DH = the row, DL = the column, CH = the row
;;     of dots, BX = the column of dots
;; Also: READ_LPEN (PCTR83)
.proc ReadPen
    mov ah, 0
    mov dx, [CrtcPort]
    add dx, 6
    in al, dx
    test al, 4                          ; 0 when the switch is on
    jnz ResetPen
    test al, 2
.if VERSION >= 3
    jnz Triggered
    jmp Return
    Triggered:
.else
    jz Return
.endif
    mov ah, 16                          ; registers 16 and 17
    mov dx, [CrtcPort]
    mov al, ah
    out dx, al
    inc dx
    in al, dx
    mov ch, al
    dec dx
    inc ah
    mov al, ah
    out dx, al
    inc dx
    in al, dx
    mov ah, ch
    mov bl, [DisplayMode]
    sub bh, bh
    cs
    mov bl, [bx+PenCorrections-ROM_BASE]
    sub ax, bx
.if VERSION >= 3
    mov bx, [PageStart]
    shr bx, 1                           ; in characters
    sub ax, bx
    jns HaveAddress
    sub ax, ax
.else
    sub ax, [PageStart]                 ; which is in bytes, so this is right for page 0 alone
    jns HaveAddress
    mov ax, 0
.endif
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
    shr dh, 1                           ; four pairs in a line
    shr dh, 1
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

    ; The caller's BX, CX and DX are dropped, into DS.
    Return:
    pop di
    pop si
    pop ds
    pop ds
    pop ds
    pop ds
    pop es
    iret
.if VERSION >= 3
    .res $FF841-*, $FF
.endif
.endproc
