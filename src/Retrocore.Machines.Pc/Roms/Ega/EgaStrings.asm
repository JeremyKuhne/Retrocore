; retrocore: style=strict

;; The EGA's state, the choice of another printing of the screen, and writing strings.

;; Interrupt $10, AH = $12: tells what the EGA has, or makes <PrintScreen> the one that prints the screen.
;; In: BL = $10 for the EGA's state, $20 for the printing
;; Out: for BL = $10, BH = 1 with a monochrome monitor, else 0; BL = the memory, 0 for 64K to 3 for 256K; CH = the
;;     feature connector's inputs, CL = the switches
;; Also: AH12 (EGATR84)
.proc ReadStateOrPrint
    cmp bl, $10
    jb Done
    je ReadState
    cmp bl, $20
    je ChoosePrinting
    jmp ReturnFromDisplay
    ChoosePrinting:
    sub dx, dx
    mov ds, dx
    cli
    mov word [PrintScreenVector], PrintScreen-EGA_BASE
    mov [PrintScreenVector+2], cs
    sti
    jmp ReturnFromDisplay
    ReadState:
    mov bh, [EgaState]
    and bh, MONOCHROME_MONITOR
    shr bh, 1
    mov al, [EgaState]
    and al, MEMORY_BITS
    mov cl, 5
    shr al, cl
    mov bl, al
    mov cl, [EgaSwitches]
    mov ch, cl
    and cl, $0F
    shr ch, 1
    shr ch, 1
    shr ch, 1
    shr ch, 1
    and ch, $0F

    ; BX and CX go back as they are now.
    pop di
    pop si
    pop dx
    pop dx
    pop dx
    pop ds
    pop es
    pop bp
    iret

    ; Nothing comes here.
    jmp ReturnFromDisplay
    Done:
    jmp ReturnFromDisplay
.endproc

;; Interrupt $10, AH = $13: writes a string. A backspace, a line feed, a carriage return and a bell do what they do on a
;; terminal.
;; In: AL = 0 or 1 for characters alone, with the attribute in BL; 2 or 3 for each with its attribute after it, except
;;     that those four have none; and 1 or 3 to leave the cursor at the end, 0 or 2 to put it back; ES:BP = the string,
;;     CX = the characters, BH = the page, DH and DL = the row and column to start at
;; Also: AH13 (EGATR84)
.proc WriteString
    cmp al, 4
    jae ReadStateOrPrint::Done
    jcxz ReadStateOrPrint::Done

    ; The page's cursor is kept.
    push bx
    mov bl, bh
    sub bh, bh
    shl bx, 1
    mov si, [bx+CursorPositions]
    pop bx
    push si
    push ax
    mov ax, $0200
    int $10
    pop ax
    NextCharacter:
    push cx
    push bx
    push ax
    xchg ah, al
    es
    mov al, [bp+0]
    inc bp
    cmp al, $0D
    je Control
    cmp al, $0A
    je Control
    cmp al, 8
    je Control
    cmp al, 7
    je Control
    mov cx, 1
    cmp ah, 2
    jb HaveAttribute
    es
    mov bl, [bp+0]
    inc bp

    ; The character, and the next column, or the next row's first. At the end of the last row, a line feed scrolls.
    HaveAttribute:
    mov ah, 9
    int $10
    inc dl
    cmp dl, [Columns]
    jb PlaceCursor
    cmp dh, [LastRow]
    jne NextRow
    mov ax, $0E*256+LINE_FEED
    int $10
    dec dh
    NextRow:
    inc dh
    sub dl, dl
    PlaceCursor:
    mov ax, $0200
    int $10
    jmps EndOfCharacter

    ; These go to <WriteTerminal>, which moves the cursor.
    Control:
    mov ah, $0E
    int $10
    mov bl, bh
    sub bh, bh
    shl bx, 1
    mov dx, [bx+CursorPositions]
    EndOfCharacter:
    pop ax
    pop bx
    pop cx
    loop NextCharacter
    pop dx                              ; the cursor as it was
    cmp al, 1
    je ReturnFromDisplay
    cmp al, 3
    je ReturnFromDisplay
    mov ax, $0200
    int $10
    ; Falls into <ReturnFromDisplay>.
.endproc

;; Ends a service: gives the caller's registers back, except AX.
;; Also: V_RET (EGATR84)
.proc ReturnFromDisplay
    pop di
    pop si
    pop bx
    pop cx
    pop dx
    pop ds
    pop es
    pop bp
    iret
.endproc
