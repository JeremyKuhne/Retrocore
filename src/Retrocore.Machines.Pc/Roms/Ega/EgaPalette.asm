; retrocore: style=strict

;; The palette and the border.

;; Writes a register of the attribute controller during the vertical retrace, and leaves the picture on. Interrupts are
;; on after it.
;; In: AH = the register, AL = the value
;; Out: AL = <PICTURE_ON>, DX = <AttributeController>
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
;; Also: PAL_SET (EGATR84)
.proc WriteAttributeRegister
    push ax
    call LoadStatusPort
    cli
    WaitForRetrace:
    in al, dx
    test al, 8
    je WaitForRetrace
    pop ax
    mov dl, <AttributeController
    xchg al, ah
    out dx, al
    xchg al, ah
    out dx, al
    mov al, PICTURE_ON
    out dx, al
    sti
    ret
.endproc

;; Turns the picture on.
;; Out: AL = <PICTURE_ON>, DX = <AttributeController>
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
;; Also: PAL_ON (EGATR84)
.proc ShowPicture
    call ResetAttributes
    mov dl, <AttributeController
    mov al, PICTURE_ON
    out dx, al
    ret
.endproc

;; Makes the attribute controller take a register's number next.
;; Out: DX = the status port, AL = the status
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
;; Also: PAL_INIT (EGATR84)
.proc ResetAttributes
    call LoadStatusPort
    in al, dx
    ret
.endproc

;; Interrupt $10, AH = $10: sets a palette register, the border, both together, or what an attribute's bit 7 does. What
;; it sets goes to a program's copy of the palette too. It does nothing while the MDA is in use.
;; In: AL = 0 to set a register: BL = which, BH = the color; 1 to set the border: BH = the color; 2 to set all: ES:DX =
;;     the 16 colors and the border's; 3 for bit 7: BL = 0 for bright backgrounds, 1 for blinking
;; Also: AH10 (EGATR84)
.proc SetPalette
    test byte [EgaState], MONOCHROME_MONITOR
    jne OnEga
    cmp byte [CrtcPort], $B4
    je Done
    OnEga:
    mov ah, al
    or ah, ah
    jne NotRegister

    ; AL = 0. BP = 1 when a program wants a copy, and ES:DI is where.
    sub bp, bp
    les di, [SaveTable]
    add di, 4
    es
    les di, [di]
    mov ax, es
    or ax, di
    je SetRegister
    inc bp
    SetRegister:
    call ResetAttributes
    mov ah, bl
    mov al, bh
    call WriteAttributeRegister
    call ShowPicture
    or bp, bp
    je Done
    mov al, bh
    sub bh, bh
    add di, bx
    es
    mov [di], al
    Done:
    jmp ReturnFromDisplay
    NotRegister:
    dec ah
    jne NotBorder

    ; AL = 1.
    sub bp, bp
    les di, [SaveTable]
    add di, 4
    es
    les di, [di]
    mov ax, es
    or ax, di
    je SetBorder
    inc bp
    SetBorder:
    call ResetAttributes
    mov ah, OVERSCAN
    mov al, bh
    call WriteAttributeRegister
    call ShowPicture
    or bp, bp
    je Done

    ; The border goes to the byte after its place. The copy's 17 bytes end at 16, where <SetColors>, <SetRegisters> and
    ; AL = 2 put it.
    add di, 17
    es
    mov [di], bh
    jmp ReturnFromDisplay
    NotBorder:
    dec ah
    jne NotAll

    ; AL = 2. The program's colors go to its copy.
    push ds
    push es
    les di, [SaveTable]
    add di, 4
    es
    les di, [di]
    mov ax, es
    or ax, di
    je NoCopy
    pop ds
    push ds
    mov si, dx
    mov cx, $0011
    rep
    movsb
    NoCopy:
    pop es
    pop ds
    mov bx, dx
    call ResetAttributes
    sub ah, ah
    NextColor:
    es
    mov al, [bx]
    call WriteAttributeRegister
    inc ah
    inc bx
    cmp ah, $10
    jb NextColor
    inc ah                              ; <OVERSCAN>
    es
    mov al, [bx]
    call WriteAttributeRegister
    call ShowPicture
    jmp ReturnFromDisplay
    NotAll:
    dec ah
    jne End

    ; AL = 3. The mode's own value for the register, with bit 3 changed.
    push bx
    call FindModeValues
    add bx, 51                          ; <VALUES_ATTRIBUTES> and <ATTRIBUTE_MODE>
    es
    mov al, [bx]
    pop bx
    or bl, bl
    jne NotBright
    and byte [ModeRegister], <~$20      ; a CGA's mode register has it in bit 5
    and al, <~8
    jmps HaveValue
    nop
    NotBright:
    dec bl
    jne HaveValue
    or byte [ModeRegister], $20
    or al, 8
    HaveValue:
    mov ah, ATTRIBUTE_MODE
    call WriteAttributeRegister
    End:
    jmp ReturnFromDisplay
.endproc
