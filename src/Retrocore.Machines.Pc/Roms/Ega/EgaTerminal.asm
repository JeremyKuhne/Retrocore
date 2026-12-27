; retrocore: style=strict

;; Writing like a terminal, and reading the mode.

;; Interrupt $10, AH = 14: writes a character on the page that is shown, and moves the cursor on, as a terminal does.
;; The screen scrolls when it is full.
;; In: AL = the character; BL = its color, in the graphics modes
;; Keeps: AL
;; Also: AHE (EGATR84)
.proc WriteTerminal
    push ax
    mov bh, [DisplayPage]

    ; DX = the page's cursor.
    push bx
    mov bl, bh
    xor bh, bh
    shl bx, 1
    mov dx, [bx+CursorPositions]
    pop bx
    cmp al, $0D
    je ReturnToStart
    cmp al, $0A
    je FeedLine
    cmp al, 8
    je GoBack
    cmp al, 7
    je Ring
    mov ah, $0A
    mov cx, 1
    int $10

    ; The next column, or the next row's first.
    inc dl
    cmp dl, [Columns]
    jne PlaceCursor
    sub dl, dl
    cmp dh, [LastRow]
    jne NextRow

    ; The last row is full. The new one gets the attribute at the cursor, which in mode 7 is always page 0's, or in the
    ; graphics modes color 0.
    Scroll:
    call StoreCursor
    mov al, [DisplayMode]
    cmp al, 4
    jb ReadAttribute
    sub bh, bh
    cmp al, 7
    jne HaveAttribute
    ReadAttribute:
    mov ah, 8
    int $10
    mov bh, ah
    HaveAttribute:
    mov ax, $0601
    sub cx, cx
    mov dh, [LastRow]
    mov dl, [Columns]
    dec dl
    CallServices:
    int $10
    Done:
    pop ax
    jmp ReturnFromDisplay
    NextRow:
    inc dh
    PlaceCursor:
    mov ah, 2
    jmps CallServices
    GoBack:
    or dl, dl
    je PlaceCursor
    dec dl
    jmps PlaceCursor
    ReturnToStart:
    sub dl, dl
    jmps PlaceCursor
    FeedLine:
    cmp dh, [LastRow]
    jne NextRow
    jmps Scroll
    Ring:
    mov bl, 2
    call Beep
    jmps Done
.endproc

;; Interrupt $10, AH = 15: reads the mode.
;; Out: AL = the mode, with bit 7 set when the EGA's last mode was set without clearing the memory; AH = the columns, BH
;;     = the page shown
;; Also: AHF (EGATR84)
.proc ReadMode
    mov ah, [Columns]
    mov bh, [DisplayPage]
    mov al, [EgaState]
    and al, MEMORY_KEPT
    or al, [DisplayMode]

    ; BX goes back as it is now.
    pop di
    pop si
    pop cx
    pop cx
    pop dx
    pop ds
    pop es
    pop bp
    iret
.endproc
