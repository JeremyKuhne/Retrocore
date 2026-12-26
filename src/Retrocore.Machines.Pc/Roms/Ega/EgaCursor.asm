; retrocore: style=strict

;; The cursor, the light pen and the pages.

;; Interrupt $10, AH = 1: sets the cursor's lines. Programs give them for a CGA's characters of 8 lines. In modes 0 to 3
;; with an Enhanced Color Display, a line below the fifth is moved down by five, to fit characters of 14.
;; In: CH = the first line, and $20 for no cursor; CL = the last line
;; Also: AH1 (EGATR84)
.proc SetCursorShape
    mov ah, CRTC_CURSOR_START
    mov [CursorShape], cx
    test byte [EgaState], OTHER_ADAPTER
    jne Write

    ; Bits 5 and 6 of a 6845's register: 01 hides the cursor. The EGA's hasn't got them, so it gets lines that don't
    ; exist.
    mov al, ch
    and al, $60
    cmp al, $20
    jne Visible
    mov cx, $1E00
    jmps Write
    Visible:
    test byte [EgaState], PLAIN_CURSOR
    jne Write
    cmp byte [DisplayMode], 3
    ja LastDone
    call IsEnhanced
    jae LastDone
    cmp ch, 4
    jbe FirstDone
    add ch, 5
    FirstDone:
    cmp cl, 4
    jbe LastDone
    add cl, 5
    LastDone:
    call FindCursorEnd
    Write:
    call WriteCrtcPair
    jmp ReturnFromDisplay
.endproc

;; Writes two registers of the CRT controller, one after the other.
;; In: AH = the first register, CH = its value, CL = the second one's
;; Out: AH = the second register, AL = its value, DX = <CrtcPort>
;; Keeps: BX, CX, SI, DI, BP, DS, ES
;; Also: M16 (EGATR84)
.proc WriteCrtcPair
    mov dx, [CrtcPort]
    mov al, ch
    call OutIndexed
    inc ah
    mov al, cl
    call OutIndexed
    ret
.endproc

;; Finds a character's place in a page of text.
;; In: AH = the row, AL = the column
;; Out: AX = the offset in bytes
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: POSITION (EGATR84)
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

;; Interrupt $10, AH = 2: moves a page's cursor.
;; In: BH = the page, DH = the row, DL = the column
;; Also: AH2 (EGATR84)
.proc MoveCursor
    call StoreCursor
    jmp ReturnFromDisplay
.endproc

;; Moves a page's cursor, on the screen too when the page is shown.
;; In: BH = the page, DH = the row, DL = the column
;; Also: SET_CPOS (EGATR84)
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
;; In: AH = the row, AL = the column
;; Out: CX = its address, in characters
;; Also: M18 (EGATR84)
.proc ShowCursor
    call FindCharacter
    mov cx, ax
    add cx, [PageStart]
    sar cx, 1
    mov ah, CRTC_CURSOR
    call WriteCrtcPair
    ret
.endproc

;; Interrupt $10, AH = 3: reads where a page's cursor is, and the cursor's shape.
;; In: BH = the page
;; Out: DH = the row, DL = the column, CH = the first line, CL = the last one
;; Also: AH3 (EGATR84)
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

;; Interrupt $10, AH = 4: reads where the light pen is. On the other adapter, the PC's own services do it.
;; Out: AH = 1 when the pen saw the screen, 0 when not; and then DH = the character's row, DL = its column, BX = the
;;     dot's column, and CX = the line, but in modes 4 to 6, and on the other adapter, CH = the line
;; Also: AH4 (EGATR84)
.proc ReadPen
    ; Modes above 7 are the EGA's, and of the others those for its monitor.
    mov al, [DisplayMode]
    cmp al, 7
    ja ReadEgaPen
    test byte [EgaState], MONOCHROME_MONITOR
    je ColorMonitor
    cmp al, 7
    je ReadEgaPen
    jmps OtherAdapter
    nop
    ColorMonitor:
    cmp al, 6
    jbe ReadEgaPen
    OtherAdapter:
    int $42
    pop di                              ; BX, CX and DX go back as they are now
    pop si
    add sp, 6
    pop ds
    pop es
    pop bp
    iret
.endproc

;; How many characters late the pen's address is, by mode.
;; Also: V1 (EGATR84)
PenDelays:
    .byte 6, 6, 7, 7, 5, 5, 4, 5
    .byte 0, 0, 0, 0, 0, 5, 6, 4, 4

    ; No mode has these.
    .byte 4, 4, 6, 6, 4, 7, 4, 7, 4

;; Reads the light pen on the EGA. It ends <ReadPen>, and gives what that says.
;; Also: READ_LPEN (EGATR84)
.proc ReadEgaPen
    mov dx, [CrtcPort]

    ; The switch must be closed, or else the pen starts again.
    add dx, 6
    in al, dx
    test al, 4
    mov ah, 0
    je SwitchClosed
    jmp RestartPen
    SwitchClosed:
    test al, 2
    jne Triggered
    jmp Done

    ; AX = the address that it saw.
    Triggered:
    mov ah, CRTC_PEN
    mov dx, [CrtcPort]
    mov al, ah
    out dx, al
    inc dx
    push ax
    in al, dx
    mov ch, al
    pop ax
    dec dx
    inc ah
    mov al, ah
    out dx, al
    inc dx
    in al, dx
    mov ah, ch

    ; Less the delay, and less half of where the page starts, as the CRT controller counts words. In modes 13 and 14,
    ; and in 15 and 16 with more than 64K, it counts bytes, so on any page but the first this is wrong.
    mov bl, [DisplayMode]
    sub bh, bh
    cs
    mov bl, [bx+PenDelays-EGA_BASE]
    sub ax, bx
    mov bx, [PageStart]
    shr bx, 1
    sub ax, bx
    jns HaveAddress
    sub ax, ax
    HaveAddress:
    mov cl, 3                           ; 8 dots, as a shift, though mode 7's characters have 9

    ; Text modes go to <Text>, and the EGA's own to <Planes>.
    cmp byte [DisplayMode], 4
    jb Text
    cmp byte [DisplayMode], 7
    je Text
    cmp byte [DisplayMode], 6
    ja Planes
    jne FindLine
    shr ax, 1                           ; an address of mode 6 is only one byte

    ; Modes 4 to 6: 40 words in a line, and every line's address stands for two lines.
    FindLine:
    mov dl, 40
    div dl
    mov ch, al
    add ch, ch
    mov bl, ah
    sub bh, bh
    cmp byte [DisplayMode], 6
    jne HaveColumn
    mov cl, 4                           ; 16 dots
    shl ah, 1
    HaveColumn:
    shl bx, cl
    mov dl, ah
    mov dh, al                          ; four pairs of lines in a row
    shr dh, 1
    shr dh, 1
    jmps Found
    nop

    ; AX = the line, DX = the column.
    Planes:
    cwd
    div word [Columns]
    mov bx, dx
    shl bx, cl
    mov cx, ax
    push dx
    cwd
    div word [CharacterHeight]
    pop dx
    mov dh, al
    jmps Found
    nop

    ; AL = the row, AH = the column.
    Text:
    div byte [Columns]
    mov dh, al
    mov dl, ah
    mov bl, ah
    xor bh, bh
    shl bx, cl
    mul byte [CharacterHeight]
    mov cx, ax
    Found:
    mov ah, 1
    RestartPen:
    push dx                             ; writing the port after the status starts the pen again
    mov dx, [CrtcPort]
    add dx, 7
    out dx, al
    pop dx
    Done:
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
;; Also: AH5 (EGATR84)
.proc ShowPage
    mov [DisplayPage], al
    mov cx, [PageLength]
    cbw
    push ax
    mul cx
    mov [PageStart], ax
    mov cx, ax

    ; In modes 0 to 7 the CRT controller counts words. Mode 6 counts bytes, but its only page starts at 0.
    mov bl, [DisplayMode]
    cmp bl, 7
    ja HaveStart
    sar cx, 1
    HaveStart:
    mov ah, CRTC_START
    call WriteCrtcPair

    ; The page's own cursor.
    pop bx                              ; the page
    shl bx, 1
    mov ax, [bx+CursorPositions]
    call ShowCursor
    jmp ReturnFromDisplay
.endproc
