; retrocore: style=strict

;; Interrupt $10's AH = 11 and $10: the palette in the attribute controller, whose 16 registers each hold the number of
;; a color, and the colors in the digital to analog converters, 256 of them.

;; How much of red, green and blue a gray has, for <MakeGray>: 30, 59 and 11 percent of 32768.
GrayWeights:
    .word 9830, 19333, 3604

;; Interrupt $10, AH = 11: sets the background and the border as a CGA's color register would, or colors 1 to 3 in the
;; graphics modes. At the monochrome ports it does nothing, and for a CGA the PC's own services do it.
;; In: BH = 0 for the background and the border, else for the set; BL = the color, 0 to 31, or the set, 0 or 1
.proc SetColors
    cmp byte [CrtcPort], <MonochromeCrtc
    je Done
    test byte [EgaState], OTHER_ADAPTER
    je OnVga
    int $42
    Done:
    jmp ReturnFromDisplay

    ; ES:DI = the program's copy of the palette, and BP = 1 if there is one.
    OnVga:
    xor bp, bp
    les di, [SaveTable]
    add di, 4
    es
    les di, [di]
    mov ax, es
    or ax, di
    je HaveCopy
    inc bp
    HaveCopy:
    call ResetAttributes
    or bh, bh
    jne GraphicsColors

    ; The color goes to <ColorRegister>. CH = the register.
    mov bh, bl
    mov al, [ColorRegister]
    and al, $E0
    and bl, $1F
    or al, bl
    mov [ColorRegister], al
    mov bl, bh
    mov ch, al

    ; A CGA's color has the intensity in bit 3, and the palette has it in bit 4.
    and bl, $0F
    mov bh, bl
    shl bl, 1
    and bl, $10
    and bh, 7
    or bl, bh
    cmp byte [DisplayMode], 3
    jbe SetBorder
    mov ah, 0
    mov al, bl
    call LoadStatusPort
    call WriteAttributeRegister
    or bp, bp
    je SetBorder
    es
    mov [di], bl
    SetBorder:
    mov ah, OVERSCAN
    mov al, bl
    call LoadStatusPort
    call WriteAttributeRegister
    or bp, bp
    je KeepSet
    es
    mov [di+16], bl

    ; BL = the set that is in <ColorRegister> now, to write the palette's colors 1 to 3 again.
    KeepSet:
    mov bl, ch
    and bl, $20
    mov cl, 5
    shr bl, cl

    ; In graphics modes, colors 1 to 3 are green, red and brown, or with set 1 cyan, magenta and white. Bit 4 of
    ; <ColorRegister> makes them bright.
    GraphicsColors:
    cmp byte [DisplayMode], 3
    jbe End
    mov al, [ColorRegister]
    and al, <~$20
    and bl, 1
    je HaveSet
    or al, $20
    HaveSet:
    mov [ColorRegister], al
    and al, $10
    or al, 2
    or bl, al
    mov ah, 1
    mov al, bl
    call LoadStatusPort
    call WriteAttributeRegister
    or bp, bp
    je Color2
    es
    mov [di+1], bl
    Color2:
    inc bl
    inc bl
    mov ah, 2
    mov al, bl
    call LoadStatusPort
    call WriteAttributeRegister
    or bp, bp
    je Color3
    es
    mov [di+2], bl
    Color3:
    inc bl
    inc bl
    mov ah, 3
    mov al, bl
    call LoadStatusPort
    call WriteAttributeRegister
    or bp, bp
    je End
    es
    mov [di+3], bl
    End:
    call ShowPicture
    jmp ReturnFromDisplay
.endproc

;; Waits for a vertical retrace, or until 327,680 looks at the status found none.
;; In: DX = the status port
;; Out: carry = set when there was none, AL = the last status, AH = 0 to 5
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc WaitForRetrace
    push cx
    xor cx, cx
    mov ah, 5
    WaitForRetrace:
    in al, dx
    test al, 8
    jne Done
    loop WaitForRetrace
    dec ah
    jne WaitForRetrace
    stc
    Done:
    pop cx
    ret
.endproc

;; Writes a register of the attribute controller during the vertical retrace, and leaves the picture on.
;; In: AH = the register, AL = the value, DX = the status port
;; Out: AL = <PICTURE_ON>
;; Keeps: AH, BX, CX, DX, SI, DI, BP, DS, ES
.proc WriteAttributeRegister
    push dx
    push bx
    mov bx, ax
    call WaitForRetrace
    pushf
    cli
    in al, dx                           ; makes the next byte a register's number
    mov dl, <AttributeController
    mov ax, bx
    xchg al, ah
    out dx, al
    xchg al, ah
    out dx, al
    mov al, PICTURE_ON
    out dx, al
    popf
    pop bx
    pop dx
    ret
.endproc

;; Reads a register of the attribute controller during the vertical retrace, and leaves the picture on.
;; In: AL = the register, DX = the status port
;; Out: AH = the value, AL = <PICTURE_ON>
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc ReadAttributeRegister
    push dx
    push bx
    mov bx, ax
    call WaitForRetrace
    pushf
    cli
    in al, dx                           ; makes the next byte a register's number
    push dx
    mov ax, bx
    mov dl, <AttributeController
    out dx, al
    inc dx
    jmps ReadIt
    ReadIt:
    in al, dx
    mov ah, al
    pop dx
    in al, dx
    jmps ShowIt
    ShowIt:
    mov dl, <AttributeController
    mov al, PICTURE_ON
    out dx, al
    popf
    pop bx
    pop dx
    ret
.endproc

;; Turns the picture on.
;; Out: AL = <PICTURE_ON>, DX = <AttributeController>
;; Keeps: AH, BX, CX, SI, DI, BP, DS, ES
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
.proc ResetAttributes
    call LoadStatusPort
    in al, dx
    ret
.endproc

;; What <SetPalette> jumps to, by AL.
PaletteFunctions:
    .word SetPaletteRegister-VGA_BASE
    .word SetBorder-VGA_BASE
    .word SetWholePalette-VGA_BASE
    .word SetBlinking-VGA_BASE
    .word ReturnFromDisplay-VGA_BASE, ReturnFromDisplay-VGA_BASE, ReturnFromDisplay-VGA_BASE
    .word ReadPaletteRegister-VGA_BASE
    .word ReadBorder-VGA_BASE
    .word ReadWholePalette-VGA_BASE
    .word ReturnFromDisplay-VGA_BASE, ReturnFromDisplay-VGA_BASE, ReturnFromDisplay-VGA_BASE
    .word ReturnFromDisplay-VGA_BASE, ReturnFromDisplay-VGA_BASE, ReturnFromDisplay-VGA_BASE
    .word SetColor-VGA_BASE
    .word ReturnFromDisplay-VGA_BASE
    .word SetColorBlock-VGA_BASE
    .word ChooseColorPage-VGA_BASE
    .word ReturnFromDisplay-VGA_BASE
    .word ReadColor-VGA_BASE
    .word ReturnFromDisplay-VGA_BASE
    .word ReadColorBlock-VGA_BASE
    .word SetColorMask-VGA_BASE
    .word ReadColorMask-VGA_BASE
    .word ReadColorPage-VGA_BASE
    .word MakeBlockGray-VGA_BASE

;; Interrupt $10, AH = $10: sets or reads the palette and the colors. The palette's colors go to a program's copy of it
;; too, if <SaveTable> has one.
;; In: AL = 0 to set a palette register, 1 the border, 2 all of them, 3 what an attribute's bit 7 does; 7 to read a
;;     palette register, 8 the border, 9 all of them; $10 to set a color, $12 several, $13 how the palette chooses among
;;     the 256; $15 to read a color, $17 several; $18 to set <ColorMask>, $19 to read it; $1A to read what $13 set, $1B
;;     to make colors gray; and what each takes
.proc SetPalette
    cbw
    mov si, ax
    shl si, 1
    cmp si, 56                          ; 28*2
    jae SetPaletteRegister::Done
    cs
    jmp word [si+PaletteFunctions-VGA_BASE]
.endproc

;; <SetPalette> with AL = 0: sets a register of the palette. In mode 19 it does nothing.
;; In: BL = the register, BH = the color
.proc SetPaletteRegister
    cmp byte [DisplayMode], $13
    je Done
    xor bp, bp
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
    call LoadStatusPort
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
.endproc

;; <SetPalette> with AL = 1: sets the border's color.
;; In: BH = the color
.proc SetBorder
    xor bp, bp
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
    mov ah, OVERSCAN
    mov al, bh
    call LoadStatusPort
    call WriteAttributeRegister
    call ShowPicture
    or bp, bp
    je Done

    ; The border goes to the byte after its place. The copy's 17 bytes end at 16, where <SetColors>, <CopyPalette> and
    ; AL = 2 put it.
    add di, 17
    es
    mov [di], bh
    Done:
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = 2: sets the 16 registers and the border. In mode 19 it does nothing.
;; In: ES:DX = the 16 colors and the border's
.proc SetWholePalette
    cmp byte [DisplayMode], $13
    je Done

    ; The colors go to the program's copy, if it has one.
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
    mov cx, 17
    rep
    movsb
    NoCopy:
    pop es
    pop ds
    mov bx, dx
    mov di, 0
    mov cx, 17
    xor bp, bp
    call LoadStatusPort
    call WritePalette
    call ShowPicture
    Done:
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = 3: tells what an attribute's bit 7 does.
;; In: BL = 0 for bright backgrounds, 1 for blinking
.proc SetBlinking
    cli
    call ResetAttributes
    mov dx, AttributeController
    mov al, ATTRIBUTE_MODE
    out dx, al
    inc dx
    in al, dx
    sti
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
    call LoadStatusPort
    call WriteAttributeRegister
    call ShowPicture
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = 7: reads a register of the palette.
;; In: BL = the register
;; Out: BH = its color
.proc ReadPaletteRegister
    mov al, bl
    call LoadStatusPort
    call ReadAttributeRegister
    mov bh, ah
    jmp ReturnWithBx
.endproc

;; <SetPalette> with AL = 8: reads the border's color.
;; Out: BH = the color
.proc ReadBorder
    mov al, OVERSCAN
    call LoadStatusPort
    call ReadAttributeRegister
    mov bh, ah
    jmp ReturnWithBx
.endproc

;; <SetPalette> with AL = 9: reads the 16 registers and the border's color.
;; In: ES:DX = where the 17 bytes go
.proc ReadWholePalette
    mov bx, dx
    call LoadStatusPort
    xor bp, bp
    call ReadPalette
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = $10: sets one of the 256 colors, gray when <GRAY_COLORS> is set or the monitor is a monochrome
;; one.
;; In: BX = the color's number, DH = red, CH = green, CL = blue, 0 to 63 each
.proc SetColor
    test byte [VgaState], GRAY_COLORS|MONOCHROME_MONITOR
    je HaveColor
    call MakeGray
    HaveColor:
    push dx
    call LoadStatusPort
    call WaitForRetrace
    pop dx
    call WriteColorValue
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = $12: sets several of the 256 colors.
;; In: BX = the first one's number, CX = how many, ES:DX = red, green and blue of each
.proc SetColorBlock
    mov di, bx
    mov bx, dx
    mov ah, HIDE_PICTURE
    call SetPicture
    mov dl, [VgaState]
    and dl, GRAY_COLORS|MONOCHROME_MONITOR
    shr dl, 1
    push ax
    call WriteColors
    pop ax                              ; as it was before
    call SetPicture
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = $13: chooses how the palette's 64 values find their place among the 256 colors: four pages of
;; 64 colors, or 16 of 16, where only the palette's bits 0 to 3 count.
;; In: BL = 0 to choose the pages' size: BH = 0 for 64, 1 for 16; or another BL to choose the page: BH = its number
.proc ChooseColorPage
    mov al, ATTRIBUTE_MODE
    call LoadStatusPort
    call ReadAttributeRegister
    or bl, bl
    jne SetPage
    mov al, ah
    or al, $80
    or bh, bh
    jne HaveMode
    and al, $7F
    HaveMode:
    mov ah, ATTRIBUTE_MODE
    call LoadStatusPort
    call WriteAttributeRegister
    call ShowPicture
    jmp ReturnFromDisplay
    SetPage:
    mov al, bh
    test ah, $80
    jne PagesOf16
    and al, 3                           ; the register has a color's bits 4 to 7, and pages of 64 need only 6 and 7
    shl al, 1
    shl al, 1
    jmps HavePage
    PagesOf16:
    and al, $0F
    HavePage:
    mov ah, COLOR_PAGE
    call LoadStatusPort
    call WriteAttributeRegister
    call ShowPicture
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = $15: reads one of the 256 colors.
;; In: BX = its number
;; Out: DH = red, CH = green, CL = blue
.proc ReadColor
    call LoadStatusPort
    call WaitForRetrace
    call ReadColorValue

    ; CX and DX go back as they are now, with the caller's DL.
    pop di
    pop si
    pop bx
    pop ax
    pop ax
    mov dl, al
    pop ds
    pop es
    pop bp
    iret
.endproc

;; <SetPalette> with AL = $17: reads several of the 256 colors.
;; In: BX = the first one's number, CX = how many, ES:DX = where red, green and blue of each go
.proc ReadColorBlock
    mov di, bx
    mov bx, dx
    mov ah, HIDE_PICTURE
    call SetPicture
    push ax
    call ReadColors
    pop ax
    call SetPicture
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = $18: sets the mask that every color's number goes through.
;; In: BL = the mask
.proc SetColorMask
    mov dx, ColorMask
    mov ax, bx
    out dx, al
    jmp ReturnFromDisplay
.endproc

;; <SetPalette> with AL = $19: reads the mask.
;; Out: BX = the mask
.proc ReadColorMask
    mov dx, ColorMask
    in al, dx
    xor ah, ah
    mov bx, ax
    ; Falls into <ReturnWithBx>.
.endproc

;; Ends a service as <ReturnFromDisplay> does, but BX goes back as it is.
.proc ReturnWithBx
    pop di
    pop si
    pop ax
    pop cx
    pop dx
    pop ds
    pop es
    pop bp
    iret
.endproc

;; <SetPalette> with AL = $1A: reads what <ChooseColorPage> chose.
;; Out: BL = 0 for pages of 64 colors, 1 for 16; BH = the page
.proc ReadColorPage
    call LoadStatusPort
    mov al, ATTRIBUTE_MODE
    call ReadAttributeRegister
    mov bl, ah
    and bl, $80
    mov cl, 7
    shr bl, cl
    mov al, COLOR_PAGE
    call LoadStatusPort
    call ReadAttributeRegister
    mov bh, ah
    or bl, bl
    jne PagesOf16
    and bh, $0C
    shr bh, 1
    shr bh, 1
    jmps ReturnWithBx
    PagesOf16:
    and bh, $0F
    jmps ReturnWithBx
.endproc

;; <SetPalette> with AL = $1B: makes several of the 256 colors gray.
;; In: BX = the first one's number, CX = how many
.proc MakeBlockGray
    mov ah, HIDE_PICTURE
    call SetPicture
    push ax
    call MakeColorsGray
    pop ax
    call SetPicture
    jmp ReturnFromDisplay
.endproc

;; Makes colors gray.
;; In: BX = the first one's number, CX = how many
;; Out: BX = the number after the last one, CX = 0
.proc MakeColorsGray
    push cx
    push bx
    call ReadColorValue
    call MakeGray
    call WriteColorValue
    pop bx
    inc bx
    pop cx
    loop MakeColorsGray
    ret
.endproc

;; Reads one of the 256 colors.
;; In: BL = its number
;; Out: DH = red, CH = green, CL = blue, DL = 0
;; Keeps: BX, SI, DI, BP, DS, ES
.proc ReadColorValue
    mov dx, ColorReadIndex
    mov al, bl
    out dx, al
    mov dx, ColorData
    pushf
    jmps ReadRed
    ReadRed:
    cli
    in al, dx
    jmps HaveRed
    HaveRed:
    and al, $3F
    mov ah, al
    in al, dx
    jmps HaveGreen
    HaveGreen:
    and al, $3F
    mov ch, al
    in al, dx
    popf
    and al, $3F
    mov cl, al
    mov dh, ah
    xor dl, dl
    ret
.endproc

;; Turns a color into the gray that is as bright, by <GrayWeights>.
;; In: DH = red, CH = green, CL = blue
;; Out: DH = CH = CL = the gray
;; Keeps: BX, SI, DI, BP, DS, ES
.proc MakeGray
    push bx
    mov al, dh
    push ax
    mov al, ch
    push ax
    mov al, cl
    and ax, $003F

    ; CX:BX = the sum.
    xor bx, bx
    xor cx, cx
    cs
    mul word [GrayWeights+4-VGA_BASE]
    add bx, ax
    adc cx, dx
    pop ax
    and ax, $003F
    cs
    mul word [GrayWeights+2-VGA_BASE]
    add bx, ax
    adc cx, dx
    pop ax
    and ax, $003F
    cs
    mul word [GrayWeights-VGA_BASE]
    add bx, ax
    adc cx, dx

    ; Twice that, rounded, has the gray in its high word.
    add bx, bx
    adc cx, cx
    add bx, $8000
    adc cx, 0
    mov dh, cl
    mov ch, cl
    pop bx
    ret
.endproc

;; Writes one of the 256 colors.
;; In: BL = its number, DH = red, CH = green, CL = blue
;; Out: DL = blue
;; Keeps: BX, CX, DH, SI, DI, BP, DS, ES
.proc WriteColorValue
    push dx
    mov al, bl
    mov dx, ColorWriteIndex
    out dx, al
    mov dx, ColorData
    pop ax                              ; AH = red, from DH
    mov al, ah
    pushf
    cli
    out dx, al
    jmps WriteGreen
    WriteGreen:
    mov al, ch
    out dx, al
    jmps WriteBlue
    WriteBlue:
    mov al, cl
    out dx, al
    popf
    mov dx, ax
    ret
.endproc

;; Sets the colors that a mode starts with: the 64 of an EGA; those of a CGA for 200 lines; black, gray and white for
;; modes 7 and 15; or the 248 of mode 19. <ColorMask> becomes $FF if it isn't.
;; In: AH = the mode, AL = 0, or not 0 for gray, BL = its lines, as <FindTextLines> gives them
.proc LoadModeColors
    push ax
    mov dx, ColorMask
    in al, dx
    cmp al, $FF
    je MaskSet
    mov al, $FF
    out dx, al
    MaskSet:
    cmp bl, 0
    mov cx, 64
    je With200
    pop ax
    push ax
    cmp ah, $0F
    je InMonochrome
    cmp ah, 7
    jne As64
    InMonochrome:
    mov si, MonochromeColors-VGA_BASE
    jmps LoadColors
    nop
    As64:
    mov si, EgaColors-VGA_BASE
    jmps Load64
    nop
    With200:
    pop ax
    push ax
    cmp ah, $13
    je In256
    mov si, CgaColors-VGA_BASE
    jmps Load64
    nop

    ; Mode 19: 24 hues in nine strengths from color 32 on, 16 grays from 16 on, and the CGA's 16 colors.
    In256:
    pop ax
    push ax
    mov bx, 32
    call LoadHues
    mov si, GrayScale-VGA_BASE
    mov cx, 16
    mov bx, 16
    call LoadGrays
    mov si, FirstColors-VGA_BASE
    mov cx, 16
    mov bx, 0
    pop ax
    push ax
    test al, 3
    je LoadColors
    add si, 16                          ; their grays are after them
    call LoadGrays
    pop ax
    jmps Done
    nop
    Load64:
    pop ax
    push ax
    test al, 3
    je LoadColors
    add si, 64                          ; their grays are after them
    mov cx, 64
    mov bx, 0
    call LoadGrays
    pop ax
    jmps Done
    nop
    LoadColors:
    pop ax
    call LoadEgaColors
    Done:
    ret
.endproc

;; Writes several of the 256 colors.
;; In: ES:BX = red, green and blue of each, CX = how many, DI = the first one's number, DX = bits 0 and 1 not both 0 to
;;     make them gray
;; Out: BX = the byte after them, CX = 0, DI = the number after the last one
;; Keeps: SI, BP, DS, ES
.proc WriteColors
    mov ax, dx
    NextColor:
    push cx
    es
    mov dh, [bx]
    inc bx
    es
    mov ch, [bx]
    inc bx
    es
    mov cl, [bx]
    inc bx
    push bx
    mov bx, di
    push ax
    test ax, 3
    je Write
    call MakeGray
    Write:
    call WriteColorValue
    pop ax
    pop bx
    pop cx
    inc di
    loop NextColor
    ret
.endproc

;; Reads several of the 256 colors.
;; In: ES:BX = where red, green and blue of each go, CX = how many, DI = the first one's number
;; Out: BX = the byte after them, CX = 0, DI = the number after the last one
;; Keeps: SI, BP, DS, ES
.proc ReadColors
    push cx
    push bx
    mov bx, di
    call ReadColorValue
    pop bx
    inc di
    es
    mov [bx], dh
    inc bx
    es
    mov [bx], ch
    inc bx
    es
    mov [bx], cl
    inc bx
    pop cx
    loop ReadColors
    ret
.endproc

;; Writes registers of the palette that follow one another, and after the last one of the 16 the border's color. When
;; they end before that, the byte after them still is written, to the second register after the last one.
;; In: ES:BX = the colors, CX = how many registers, DI = the first one, DX = the status port, BP = 1 when a byte that
;;     isn't a color comes before the border's, as in a mode's values, else 0
;; Keeps: DX, SI, DI, BP, DS, ES
.proc WritePalette
    push dx
    in al, dx
    mov ax, di
    xchg ah, al
    NextRegister:
    cmp ah, $10
    je SetBorder
    jg Done
    es
    mov al, [bx]
    pop dx
    push dx
    call WriteAttributeRegister
    inc ah
    inc bx
    loop NextRegister
    SetBorder:
    or bp, bp
    je HavePlace
    inc bx
    HavePlace:
    inc ah                              ; the border's register, when the palette's 16 were written
    es
    mov al, [bx]
    pop dx
    call WriteAttributeRegister
    ret
    Done:
    pop dx
    ret
.endproc

;; Reads the palette's 16 registers and the border's color.
;; In: ES:BX = where they go, DX = the status port, BP = 1 to leave out a byte before the border's, as in a mode's
;;     values, else 0
;; Keeps: CX, DX, SI, BP, DS, ES
.proc ReadPalette
    mov di, bx
    sub bl, bl
    NextRegister:
    mov al, bl
    call ReadAttributeRegister
    es
    mov [di], ah
    inc bl
    inc di
    cmp bl, $10
    jb NextRegister
    or bp, bp
    je ReadBorder
    inc di
    ReadBorder:
    mov al, OVERSCAN
    call ReadAttributeRegister
    es
    mov [di], ah
    ret
.endproc

;; Sets the colors from 0 on from an EGA's six bits each: bits 2, 1 and 0 are two thirds of red, green and blue, and
;; bits 5, 4 and 3 one third.
;; In: CS:SI = the colors, CL = how many
;; Out: SI = the byte after them, BL = CL
.proc LoadEgaColors
    mov bl, 0
    NextColor:
    push cx
    mov bh, 3
    cs
    mov ah, [si]
    inc si
    NextPart:
    mov al, 0
    test ah, 4
    je NoTwoThirds
    add al, $2A
    NoTwoThirds:
    test ah, $20
    je NoOneThird
    add al, $15
    NoOneThird:
    push ax
    shl ah, 1
    dec bh
    jne NextPart

    ; CL = blue, CH = green, DH = red.
    pop ax
    mov cl, al
    pop ax
    mov ch, al
    pop ax
    mov dh, al
    push si
    push bx
    xor bh, bh
    call WriteColorValue
    pop bx
    pop si
    inc bl
    pop cx
    cmp bl, cl
    jl NextColor
    ret
.endproc

;; Sets colors to grays.
;; In: CS:SI = the grays, BX = the first color, CX = how many
;; Out: SI = the byte after them, BX = CX = the color after the last one
.proc LoadGrays
    add cx, bx
    NextColor:
    push cx
    cs
    mov cl, [si]
    mov ch, cl
    mov dh, cl
    push si
    push bx
    call WriteColorValue
    pop bx
    pop si
    inc si
    inc bx
    pop cx
    cmp bx, cx
    jl NextColor
    ret
.endproc

;; The 64 colors of an EGA, for <LoadEgaColors>, and then their grays.
EgaColors:
.repeat 64, color
    .byte color
.endrepeat

    .byte $00, $05, $11, $1C, $08, $0B, $25, $28, $02, $07, $1B, $20, $0F, $14, $28, $2C
    .byte $0C, $11, $25, $2A, $14, $1E, $32, $36, $0F, $13, $27, $2C, $1B, $20, $34, $39
    .byte $06, $0B, $1F, $24, $13, $18, $2C, $30, $09, $0D, $21, $26, $15, $1A, $2E, $33
    .byte $13, $17, $2B, $30, $1F, $24, $38, $3D, $0E, $18, $2D, $32, $20, $24, $38, $3F

;; The colors for 200 lines, for <LoadEgaColors>, and then their grays. In a palette for them, bit 4 is the intensity,
;; and bits 3 and 5 have no effect. Color 6 is a brown.
CgaColors:
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $00, $01, $02, $03, $04, $05, $14, $07
    .byte $38, $39, $3A, $3B, $3C, $3D, $3E, $3F, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $00, $01, $02, $03, $04, $05, $14, $07
    .byte $38, $39, $3A, $3B, $3C, $3D, $3E, $3F, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $00, $05, $11, $1C, $08, $0B, $14, $28, $00, $05, $11, $1C, $08, $0B, $14, $28
    .byte $0E, $18, $2D, $32, $20, $24, $38, $3F, $0E, $18, $2D, $32, $20, $24, $38, $3F
    .byte $00, $05, $11, $1C, $08, $0B, $14, $28, $00, $05, $11, $1C, $08, $0B, $14, $28
    .byte $0E, $18, $2D, $32, $20, $24, $38, $3F, $0E, $18, $2D, $32, $20, $24, $38, $3F

;; The colors for modes 7 and 15, for <LoadEgaColors>: a palette's bits 3 and 4 choose black, gray or white.
MonochromeColors:
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $07, $07, $07, $07, $07, $07, $07, $07
    .byte $07, $07, $07, $07, $07, $07, $07, $07, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $07, $07, $07, $07, $07, $07, $07, $07
    .byte $07, $07, $07, $07, $07, $07, $07, $07, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F

;; Mode 19's first 16 colors, for <LoadEgaColors>, and then their grays.
FirstColors:
    .byte $00, $01, $02, $03, $04, $05, $14, $07, $38, $39, $3A, $3B, $3C, $3D, $3E, $3F
    .byte $00, $05, $11, $1C, $08, $0B, $14, $28, $0E, $18, $2D, $32, $20, $24, $38, $3F

;; Mode 19's colors 16 to 31.
GrayScale:
    .byte $00, $05, $08, $0B, $0E, $11, $14, $18, $1C, $20, $24, $28, $2D, $32, $38, $3F

;; How strong red is in the 24 hues of mode 19, for <LoadHues>: three sets with the whole strength, about half and about
;; a quarter of it, and in each the colors strong, paler and palest.
HueStrengths:
    .byte $00, $10, $1F, $2F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $2F, $1F, $10
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $1F, $27, $2F, $37, $3F, $3F, $3F, $3F
    .byte $3F, $3F, $3F, $3F, $3F, $37, $2F, $27, $1F, $1F, $1F, $1F, $1F, $1F, $1F, $1F
    .byte $2D, $31, $36, $3A, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3F, $3A, $36, $31
    .byte $2D, $2D, $2D, $2D, $2D, $2D, $2D, $2D, $00, $07, $0E, $15, $1C, $1C, $1C, $1C
    .byte $1C, $1C, $1C, $1C, $1C, $15, $0E, $07, $00, $00, $00, $00, $00, $00, $00, $00
    .byte $0E, $11, $15, $18, $1C, $1C, $1C, $1C, $1C, $1C, $1C, $1C, $1C, $18, $15, $11
    .byte $0E, $0E, $0E, $0E, $0E, $0E, $0E, $0E, $14, $16, $18, $1A, $1C, $1C, $1C, $1C
    .byte $1C, $1C, $1C, $1C, $1C, $1A, $18, $16, $14, $14, $14, $14, $14, $14, $14, $14
    .byte $00, $04, $08, $0C, $10, $10, $10, $10, $10, $10, $10, $10, $10, $0C, $08, $04
    .byte $00, $00, $00, $00, $00, $00, $00, $00, $08, $0A, $0C, $0E, $10, $10, $10, $10
    .byte $10, $10, $10, $10, $10, $0E, $0C, $0A, $08, $08, $08, $08, $08, $08, $08, $08
    .byte $0B, $0C, $0D, $0F, $10, $10, $10, $10, $10, $10, $10, $10, $10, $0F, $0D, $0C
    .byte $0B, $0B, $0B, $0B, $0B, $0B, $0B, $0B

;; Sets mode 19's nine sets of 24 colors. Each goes around the hues from blue to red to green. Blue is as strong as red
;; is 8 colors on, and green as red is 16 on.
;; In: BX = the first color, AL = 0, or not 0 for gray
.proc LoadHues
    mov bp, bx
    mov cx, 9
    mov si, HueStrengths-VGA_BASE
    NextSet:
    push cx
    mov bx, 0
    NextHue:
    push bx
    cs
    mov dh, [bx+si]
    add bl, 8
    cmp bl, 24
    jl HaveBlue
    sub bl, 24
    HaveBlue:
    cs
    mov cl, [bx+si]
    add bl, 8
    cmp bl, 24
    jl HaveGreen
    sub bl, 24
    HaveGreen:
    cs
    mov ch, [bx+si]
    push si
    push ax
    mov bx, bp
    test al, 3
    je Write
    call MakeGray
    Write:
    call WriteColorValue
    pop ax
    pop si
    inc bp
    pop bx
    inc bl
    cmp bl, 24
    jl NextHue
    add si, 24
    pop cx
    loop NextSet
    ret
.endproc
