; retrocore: style=strict

;; Interrupt $10's AH = 14 and $13: writing as a terminal does, and strings.

;; Interrupt $10, AH = 14: writes a character on the page that is shown, and moves the cursor on, as a terminal does.
;; The screen scrolls when it is full.
;; In: AL = the character; BL = its color, in the graphics modes
.proc WriteTerminal
    mov bh, [DisplayPage]

    ; SI = the page * 2.
    mov si, bx
    mov cl, 8
    shr si, cl
    shl si, 1
    mov dx, [si+CursorPositions]
    call WriteOnPage
    jmp ReturnFromDisplay
.endproc

;; Does what <WriteTerminal> says, on any page, but for scrolling a text mode's page that isn't shown.
;; In: AL = the character, BL = its color, BH = the page, DH and DL = the row and column of its cursor, DS = 0
;; Out: AL = the character
;; Keeps: AH
.proc WriteOnPage
    push ax
    cmp al, CARRIAGE_RETURN
    jbe Control
    Write:
    push ds
    push bx
    push dx
    mov cx, 1
    call WriteAlone
    pop dx
    pop bx
    pop ds
    inc dl
    cmp dl, [Columns]
    jne Move
    xor dl, dl
    cmp dh, [LastRow]
    jne NextRow

    ; The last row is full: the page scrolls up a row. In a text mode the new row has the attribute of the character at
    ; the cursor, and in a graphics mode color 0.
    Scroll:
    call StoreCursor
    mov ah, [DisplayMode]
    call IsTextMode
    je InText
    mov ah, 0
    jmps HaveAttribute
    InText:
    push ds
    push bx
    call ReadHere
    pop bx
    pop ds

    ; In the modes with planes <ScrollWindowUp> works on the page in <DisplayPage>. In the text modes it works on the
    ; one at <PageStart>, so for a string on another page the page that is shown scrolls.
    HaveAttribute:
    mov bl, [DisplayPage]
    mov [DisplayPage], bh
    push bx
    mov bh, ah
    mov al, 1
    sub cx, cx
    mov dh, [LastRow]
    mov dl, [Columns]
    dec dl
    push ds
    call ScrollWindowUp
    pop ds
    pop bx
    mov [DisplayPage], bl
    Done:
    pop ax
    ret
    NextRow:
    inc dh
    Move:
    call StoreCursor
    jmps Done
    Control:
    je ReturnCarriage
    cmp al, LINE_FEED
    je FeedLine
    cmp al, BELL
    je Ring
    cmp al, BACKSPACE
    jne Write
    or dl, dl
    je Move
    dec dx
    jmps Move
    ReturnCarriage:
    xor dl, dl
    jmps Move
    FeedLine:
    cmp dh, [LastRow]
    jne NextRow
    jmps Scroll
    Ring:
    mov cx, ERROR_TONE
    mov bl, 1
    call Beep
    jmps Done
.endproc

;; Interrupt $10, AH = $13: writes a string. A backspace, a line feed, a carriage return and a bell do what they do on a
;; terminal.
;; In: AL = 0 or 1 for characters alone, with the attribute in BL; 2 or 3 for each with its attribute after it, except
;;     that those four have none; and 1 or 3 to leave the cursor at the end, 0 or 2 to put it back; ES:BP = the string,
;;     CX = the characters, BH = the page, DH and DL = the row and column to start at
.proc WriteString
    cmp al, 4
    jae Done
    jcxz Done

    ; SI = the page * 2. The cursor's place from before stays on the stack.
    mov si, bx
    push cx
    mov cl, 8
    shr si, cl
    pop cx
    shl si, 1
    push word [si+CursorPositions]
    push si
    push ax
    push cx
    push dx
    call StoreCursor
    pop dx
    pop cx
    pop ax
    pop si
    NextCharacter:
    push cx
    push bx
    push ax
    xchg ah, al
    es
    mov al, [bp+0]
    inc bp
    cmp al, BACKSPACE
    je Control
    cmp al, $0D
    je Control
    cmp al, $0A
    je Control
    cmp al, BELL
    jne Ordinary
    Control:
    push si
    push dx
    push es
    push bp
    push ds
    call WriteOnPage
    pop ds
    pop bp
    pop es
    pop dx
    pop si
    mov dx, [si+CursorPositions]        ; where the cursor is now
    pop ax
    pop bx
    pop cx
    jmps MoveOn
    Done:
    jmp ReturnFromDisplay
    Ordinary:
    mov cx, 1
    cmp ah, 2
    jb HaveAttribute
    es
    mov bl, [bp+0]
    inc bp
    HaveAttribute:
    push si
    push dx
    push es
    push bp
    push ds
    call WriteHere
    pop ds
    pop bp
    pop es
    pop dx
    pop si
    pop ax
    pop bx
    pop cx

    ; The next column, or the next row, or the screen scrolls.
    inc dl
    cmp dl, [Columns]
    jb MoveOn
    mov dl, [LastRow]
    inc dl
    inc dh
    cmp dh, dl
    mov dl, 0
    jb MoveOn
    dec dh
    push ax
    push bx
    push cx
    push dx
    push si
    push es
    push bp
    push ds
    mov al, LINE_FEED
    call WriteOnPage
    pop ds
    pop bp
    pop es
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    MoveOn:
    push si
    push ax
    push cx
    push dx
    call StoreCursor
    pop dx
    pop cx
    pop ax
    pop si
    loop More
    pop dx                              ; the cursor's place from before
    test al, 1
    jne Done
    call StoreCursor
    jmps Done
    More:
    jmp NextCharacter
.endproc
