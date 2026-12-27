; retrocore: style=strict

;; Cassette BASIC's first key, writing to the screen as a terminal, and the beeps.

;; Interrupt 9 when Cassette BASIC starts, until its first key. Esc starts the Keyboard Adventure in the ROM. Ctrl and
;; Esc type what loads a program from the cassette. Any other scan code, also Ctrl's when it goes up, puts the usual
;; interrupt back.
;; In: AL = the key's scan code
;; Also: NEW_INT_9 (PCJR83)
.proc FirstKey
    cmp al, 1
    je EscDown
    cmp al, 29
    je CtrlDown
    call SetKeyboardVector
    int 9
    iret
    ;; Also: CTRL_KEY (PCJR83)
    CtrlDown:
    or byte [ShiftState], 4
    iret
    ;; Also: ESC_KEY (PCJR83)
    EscDown:
    test byte [ShiftState], 4
    je Adventure
    mov byte [ShiftState], 0
    push ds
    pop es
    push ds
    push cs
    pop ds
    mov si, LoadCommand-ROM_BASE
    mov di, KeyBuffer
    mov cx, $000F
    nop
    ;; Also: T_LOOP (PCJR83)
    NextCharacter:
    lodsb
    stosw                               ; the character, with the scan code that is in AH
    loop NextCharacter
    pop ds
    mov word [KeyBufferHead], KeyBuffer
    mov word [KeyBufferTail], $003C
    call SetKeyboardVector
    iret
    ;; Also: ESC_ONLY (PCJR83)
    Adventure:
    call SetKeyboardVector
    mov cx, StartAdventure-ROM_BASE
    jmp cx
.endproc

;; What Ctrl and Esc type.
;; Also: CAS_LOAD (PCJR83)
LoadCommand:
    .byte "LOAD ", '"', "CAS1:", '"', ",R"
    .byte 13

;; Function 14: writes a character on the page that shows, as a terminal does, and moves on. Backspace, line feed,
;; carriage return and bell do what they say. It scrolls at the end of the screen.
;; In: AL = the character, BL = its color, in the graphics modes
;; Also: WRITE_TTY (PCJR83)
.proc WriteTerminal
    push ax
    push ax
    mov bh, [DisplayPage]
    push bx
    mov bl, bh
    xor bh, bh
    shl bx, 1
    mov dx, [bx+CursorPositions]
    pop bx
    pop ax
    cmp al, 8
    je Backspace
    cmp al, $0D
    je CarriageReturn
    cmp al, $0A
    je LineFeed
    cmp al, 7
    je Bell
    mov ah, 10
    mov cx, 1
    int $10
    inc dl
    cmp dl, [Columns]
    jnz SetCursor
    xor dl, dl
    LineFeed:
    cmp dh, 24
    jnz NextLine
    mov ah, 2
    int $10
    mov al, [DisplayMode]
    cmp al, 4
    jc ReadAttribute
    xor bh, bh
    jmps ScrollLine
    ReadAttribute:
    mov ah, 8
    int $10
    mov bh, ah
    ScrollLine:
    mov ax, $0601
    sub cx, cx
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
    Backspace:
    or dl, dl
    je SetCursor
    dec dl
    jmps SetCursor
    CarriageReturn:
    xor dl, dl
    jmps SetCursor
    Bell:
    mov bl, 2
    call Beep
    jmps Return
.endproc

;; Sounds short beeps, with a rest after each and a longer one after the last.
;; In: DL = how many
;; Keeps: BX, DH, SI, DI, BP, DS, ES
;; Also: ERR_BEEP (PCJR83)
.proc ErrorBeeps
    pushf
    push bx
    cli
    NextBeep:
    mov bl, 1
    call Beep
    Wait:
    loop Wait
    dec dl
    jnz NextBeep
    LongWait:
    loop LongWait
    LongerWait:
    loop LongerWait
    pop bx
    popf
    ret
.endproc

;; Moves the cursor.
;; In: BH = the page, DH = the row, DL = the column
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: SET_CURSOR (PCJR83)
.proc SetCursorPlace
    mov ah, 2
    push di
    push si
    int $10
    pop si
    pop di
    ret
.endproc
