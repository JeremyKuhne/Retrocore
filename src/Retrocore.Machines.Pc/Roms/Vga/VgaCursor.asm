; retrocore: style=strict

;; Interrupt $10's AH = 1 to 5: the cursor, the light pen and the page shown.

;; Interrupt $10, AH = 1: sets the cursor's lines. Programs give them for a CGA's characters of 8 lines, and <FitCursor>
;; makes them fit higher ones.
;; In: CH = the first line, and $20 for no cursor; CL = the last line
.proc SetCursorShape
    call ChangeCursorShape
    jmp ReturnFromDisplay
.endproc

;; Does what <SetCursorShape> says.
;; In: CX = the lines, DS = 0
.proc ChangeCursorShape
    mov [CursorShape], cx
    test byte [EgaState], OTHER_ADAPTER
    jne Write

    ; Bits 5 and 6 of a 6845's register: 01 hides the cursor. An EGA hasn't got them, so its BIOS and this one give
    ; lines that don't exist.
    mov al, ch
    and al, $60
    cmp al, $20
    jne Visible
    mov cx, $1E00
    jmps Write
    Visible:
    test byte [EgaState], PLAIN_CURSOR
    jne Write
    mov ah, [DisplayMode]
    call IsTextMode
    jne Write
    mov al, [CharacterHeight]
    call FitCursor
    Write:
    mov al, CRTC_CURSOR_START
    call WriteCrtcPair
    ret
.endproc

;; Changes the cursor's lines from those for a CGA's characters to where the same ones are in higher characters.
;;
;; Lines that are at the bottom already stay, and so do a last line up to 3 and numbers above 31. If the last line is
;; above the first, the cursor goes from the last one to the bottom, except when it is 0. A cursor of up to three lines
;; goes to the bottom, and in characters of 14 lines or more a line higher. Others go to the bottom, from the middle if
;; they start below line 2.
;; In: CH = the first line, CL = the last one, AL = the characters' height
;; Out: CX = the lines
;; Keeps: AL, BX, SI, DI, BP, DS, ES
.proc FitCursor
    test cx, $E0E0
    jne Done
    mov dl, al
    dec dl                              ; DL = the last line of a character, DH = the one before it
    mov dh, dl
    dec dh
    cmp cl, ch
    jb Split
    mov ah, ch
    or ah, cl
    cmp ah, al
    jae Change
    cmp cl, dl
    je Done
    cmp ch, dh
    je Done
    jmps Change
    Split:
    cmp cl, 0
    je Done
    mov ch, dl
    xchg cl, ch
    jmps Done
    Change:
    cmp cl, 3
    jbe Done

    ; Three lines at most?
    mov ah, ch
    add ah, 2
    cmp ah, cl
    jb Large
    sub ch, cl
    add ch, dl
    mov cl, dl
    cmp al, $0E
    jl Done
    sub cx, $0101
    jmps Done
    Large:
    cmp ch, 2
    ja HalfBlock
    mov cl, dl
    jmps Done
    HalfBlock:
    mov ch, al
    shr ch, 1
    mov cl, dl
    Done:
    ret
.endproc

;; Interrupt $10, AH = 2: moves a page's cursor.
;; In: BH = the page, DH = the row, DL = the column
.proc MoveCursor
    call StoreCursor
    jmp ReturnFromDisplay
.endproc

;; Moves a page's cursor, on the screen too when the page is shown.
;; In: BH = the page, DH = the row, DL = the column
.proc StoreCursor
    mov cl, bh
    xor ch, ch
    shl cx, 1
    mov si, cx
    mov [si+CursorPositions], dx
    cmp [DisplayPage], bh
    jne Done
    mov ax, dx
    call ShowCursor
    Done:
    ret
.endproc

;; Moves the cursor on the screen.
;; In: AH = the row, AL = the column, DS = 0
;; Out: CX = its address, in characters
.proc ShowCursor
    call FindCharacter
    mov cx, ax
    add cx, [PageStart]
    sar cx, 1
    mov al, CRTC_CURSOR
    ; Falls into <WriteCrtcPair>.
.endproc

;; Writes two registers of the CRT controller, one after the other.
;; In: AL = the first register, CH = its value, CL = the second one's, DS = 0
;; Out: AL = the second register, AH = CL, DX = <CrtcPort>
;; Keeps: BX, CX, SI, DI, BP, DS, ES
.proc WriteCrtcPair
    mov dx, [CrtcPort]
    mov ah, ch
    out dx, ax
    inc al
    mov ah, cl
    out dx, ax
    ret
.endproc

;; Finds a character's place in a page of text.
;; In: AH = the row, AL = the column
;; Out: AX = the offset in bytes
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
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

;; Interrupt $10, AH = 3: reads where a page's cursor is, and the cursor's shape.
;; In: BH = the page
;; Out: DH = the row, DL = the column, CH = the first line, CL = the last one
.proc ReadCursor
    mov bl, bh
    xor bh, bh
    shl bx, 1
    mov dx, [bx+CursorPositions]
    mov cx, [CursorShape]

    ; CX and DX go back as they are now.
    pop di
    pop si
    pop bx
    pop ax
    pop ax
    pop ds
    pop es
    pop bp
    iret
.endproc

;; Interrupt $10, AH = 4: reads where the light pen is. The VGA hasn't got one. On the other adapter, the PC's own
;; services do it.
;; Out: AH = 0 on the VGA; else what the PC's own services give
.proc ReadPen
    test byte [EgaState], OTHER_ADAPTER
    jne OnOther
    sub ax, ax
    jmp ReturnFromDisplay
    OnOther:
    mov ah, 4
    int $42
    pop di                              ; BX, CX and DX go back as they are now
    pop si
    add sp, 6
    pop ds
    pop es
    pop bp
    iret
.endproc

;; Interrupt $10, AH = 5: shows a page.
;; In: AL = the page
.proc ShowPage
    mov [DisplayPage], al
    mov cx, [PageLength]
    cbw
    push ax
    mul cx
    mov [PageStart], ax
    mov cx, ax
    cmp byte [DisplayMode], 7           ; a word's address in modes 0 to 7, except mode 6, which has one page
    ja HaveAddress
    sar cx, 1
    HaveAddress:
    mov al, CRTC_START
    call WriteCrtcPair

    ; The page's own cursor.
    pop bx                              ; the page
    shl bx, 1
    mov ax, [bx+CursorPositions]
    call ShowCursor
    jmp ReturnFromDisplay
.endproc
