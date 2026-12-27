; retrocore: style=strict

;; Interrupt $10's AH = 8, 9 and 10: reading and writing the character at the cursor. Each kind of memory has its own
;; routines, which <MemoryKinds> chooses.

;; Interrupt $10, AH = 8: reads the character at a page's cursor.
;; In: BH = the page
;; Out: AL = the character, or 0 when no shape is like the dots; AH = the attribute in the text modes
.proc ReadCharacter
    call ReadHere
    jmp ReturnFromDisplay
.endproc

;; Does what <ReadCharacter> says, for <WriteTerminal> too.
;; In: BH = the page, DS = 0
;; Out: AL = the character, AH = its attribute in the text modes
.proc ReadHere
    mov al, [DisplayMode]
    xor ah, ah
    shl ax, 1
    mov si, ax
    cs
    mov si, [si+MemoryKinds-VGA_BASE]
    shl si, 1
    cmp si, 5*2
    jae Done
    cs
    call word [si+ReadsCharacter-VGA_BASE]
    Done:
    ret
.endproc

;; What reads a character, by the kind of memory.
ReadsCharacter:
    .word ReadHere::Done-VGA_BASE
    .word ReadText-VGA_BASE
    .word ReadCgaCharacter-VGA_BASE
    .word ReadPlanes-VGA_BASE
    .word ReadBytes-VGA_BASE

;; Reads the character at a page's cursor, in the text modes.
;; In: BH = the page, DS = 0
;; Out: AL = the character, AH = its attribute; interrupts are off after it on a CGA in 80 columns
.proc ReadText
    call ChooseMemory
    xor ch, ch
    mov cl, bh
    mov di, cx
    shl di, 1
    mov ax, [di+CursorPositions]
    mov bx, [PageLength]
    mov dx, [Columns]
    call FindTextPlace
    mov si, di

    ; DX = the status, for a CGA's 80 columns: the picture must be on and go off, so that the reading makes no snow.
    mov dx, [CrtcPort]
    add dx, 6
    test byte [EgaState], WAIT_FOR_RETRACE
    push es
    pop ds
    je Read
    WaitForPicture:
    in al, dx
    test al, 1
    jne WaitForPicture
    cli
    WaitForNoPicture:
    in al, dx
    test al, 1
    je WaitForNoPicture
    Read:
    lodsw
    ret
.endproc

;; Finds a character's place in the text modes.
;; In: AH = the row, AL = the column, CX = the page, BX = the bytes in a page, DL = the columns in a row
;; Out: DI = its address, CX = the column
;; Keeps: BX, DX, SI, BP, DS, ES
.proc FindTextPlace
    xor di, di
    jcxz HavePage
    NextPage:
    add di, bx
    loop NextPage
    HavePage:
    mov cx, ax
    mov al, ah
    mul dl
    xor ch, ch
    add ax, cx
    shl ax, 1
    add di, ax
    ret
.endproc

;; Reads the character at page 0's cursor in modes 4 to 6, by comparing its dots with the shapes of all 256.
;; In: DS = 0
;; Out: AL = the character, or 0 when nothing is like it
.proc ReadCgaCharacter
    call ChooseMemory
    mov ax, [CursorPositions]
    call FindCgaPlace
    mov si, ax
    mov ah, [DisplayMode]
    push es
    pop ds
    sub sp, 8
    mov bp, sp
    call ReadCgaShape
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    push ds

    ; Characters 0 to 127, and then the others, unless <UpperFontVector> is 0.
    les di, [FontVector]
    mov ax, 0
    mov dx, $0080
    mov bx, 8
    call RecognizeCharacter
    pop ds
    jb Done
    les di, [UpperFontVector]
    mov ax, es
    or ax, di
    je Done
    mov ax, $0080
    mov dx, $0080
    mov bx, 8
    call RecognizeCharacter
    Done:
    add sp, 8
    ret
.endproc

;; Finds a character's place in modes 4 to 6: each row has four even lines of <Columns> bytes, or twice that in modes 4
;; and 5, and the odd ones are elsewhere.
;; In: AH = the row, AL = the column
;; Out: AX = the offset of the character's first line, which modes 4 and 5 double
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc FindCgaPlace
    push bx
    mov bx, ax
    mov al, ah
    mul byte [Columns]
    shl ax, 1
    shl ax, 1
    sub bh, bh
    add ax, bx
    pop bx
    ret
.endproc

;; Reads a character's eight lines in modes 4 to 6.
;; In: DS:SI = the first line, which modes 4 and 5 double here; AH = the mode, SS:BP = where the lines go
;; Keeps: BX, DI, BP, DS, ES
.proc ReadCgaShape
    cmp ah, 6
    jne TwoBitDots

    ; Mode 6: four pairs of an even line and an odd one.
    mov dh, 4
    NextPair:
    mov al, [si]
    mov [bp+0], al
    inc bp
    mov al, [si+$2000]
    mov [bp+0], al
    inc bp
    add si, 80
    dec dh
    jne NextPair
    jmps Done

    ; Modes 4 and 5.
    TwoBitDots:
    shl si, 1
    mov dh, 4
    NextColorPair:
    call ReadColorByte
    add si, $2000
    call ReadColorByte
    sub si, $2000-80
    dec dh
    jne NextColorPair
    Done:
    sub bp, 8
    ret
.endproc

;; Reads eight dots of modes 4 and 5 as a character's line: a dot of any color but 0 is a 1.
;; In: DS:SI = the two bytes, SS:BP = where the line goes
;; Out: BP = the next byte
;; Keeps: BX, SI, DI, DS, ES
.proc ReadColorByte
    mov ah, [si]
    mov al, [si+1]
    mov cx, $C000                       ; a dot's two bits, the leftmost first
    mov dl, 0
    NextDot:
    test cx, ax
    clc                                 ; this leaves the zero flag as it is
    je HaveBit
    stc
    HaveBit:
    rcl dl, 1
    shr cx, 1
    shr cx, 1
    jae NextDot
    mov [bp+0], dl
    inc bp
    ret
.endproc

;; Reads the character at a page's cursor in the modes with four planes, by comparing its dots with the shapes. A dot of
;; color 0 is a 0, and any other one a 1.
;; In: BH = the page, DS = 0
;; Out: AL = the character, or 0 when nothing is like it
.proc ReadPlanes
    mov dx, PLANES_SEGMENT
    mov es, dx

    ; BH's bits, twice: SI = the page * 2.
    mov si, bx
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shl si, 1
    mov ax, [si+CursorPositions]
    call FindPlanesPlace

    ; The dots go on the stack.
    mov si, ax
    mov bx, [CharacterHeight]
    sub sp, bx
    mov bp, sp

    ; In read mode 1, a byte has a 1 for each dot of color 0.
    mov dx, GraphicsController
    mov ax, 8*256+GRAPHICS_MODE
    out dx, ax
    mov cx, [Columns]
    call ReadPlanesShape
    mov ax, GRAPHICS_MODE
    out dx, ax
    les di, [FontVector]
    mov ax, 0
    mov dx, $0100
    call RecognizeCharacter
    add sp, bx
    ret
.endproc

;; Finds a character's place in the modes with four planes.
;; In: BH = the page, AH = the row, AL = the column, DS = 0
;; Out: AX = the offset of the character's first line
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc FindPlanesPlace
    push bx
    push cx
    push dx
    sub ch, ch
    mov cl, bh
    mov bx, ax
    mov al, ah
    mul byte [Columns]
    mul word [CharacterHeight]
    sub bh, bh
    add ax, bx
    mov bx, [PageLength]
    jcxz HavePage
    NextPage:
    add ax, bx
    loop NextPage
    HavePage:
    pop dx
    pop cx
    pop bx
    ret
.endproc

;; Reads a character's lines from the planes in read mode 1, turned to ones for the dots that aren't of color 0.
;; In: ES:SI = the first line, CX = the bytes in a line, BX = the character's lines, SS:BP = where they go
;; Keeps: BX, CX, DX, DI, BP, DS, ES
.proc ReadPlanesShape
    push bx
    NextLine:
    es
    mov al, [si]
    not al
    mov [bp+0], al
    inc bp
    add si, cx
    dec bx
    jne NextLine
    pop bx
    sub bp, bx
    ret
.endproc

;; Reads the character at page 0's cursor in mode 19, by comparing its dots with the shapes. A dot of color 0 is a 0,
;; and any other one a 1.
;; In: DS = 0
;; Out: AL = the character, or 0 when nothing is like it
.proc ReadBytes
    mov dx, PLANES_SEGMENT
    mov es, dx
    mov ax, [CursorPositions]
    call FindBytesPlace

    ; The dots go on the stack, 1 for any color but 0.
    mov si, ax
    mov bx, [CharacterHeight]
    sub sp, bx
    mov bp, sp
    mov dx, [Columns]
    call ReadBytesShape
    les di, [FontVector]
    mov ax, 0
    mov dx, $0100
    call RecognizeCharacter
    add sp, bx
    ret
.endproc

;; Finds a character's place in mode 19.
;; In: AH = the row, AL = the column, DS = 0
;; Out: AX = the offset of the character's first line, BX = the row and the column
;; Keeps: CX, SI, DI, BP, DS, ES
.proc FindBytesPlace
    mov bx, ax
    mov al, ah
    mul byte [Columns]
    mul word [CharacterHeight]
    add al, bl
    adc ah, 0
    shl ax, 1
    shl ax, 1
    shl ax, 1
    ret
.endproc

;; Reads a character's lines in mode 19.
;; In: ES:SI = the first line, DX = the columns in a line, BX = the character's lines, SS:BP = where they go
;; Keeps: BX, DX, DI, BP, DS, ES
.proc ReadBytesShape
    push bx
    NextLine:
    push bx
    mov bh, $80
    sub ah, ah
    mov cx, 8
    NextDot:
    es
    mov al, [si]
    cmp al, 0
    je HaveDot
    or ah, bh
    HaveDot:
    ror bh, 1
    inc si
    loop NextDot
    mov [bp+0], ah
    inc bp
    sub si, 8
    mov cx, dx
    shl cx, 1
    shl cx, 1
    shl cx, 1
    add si, cx
    pop bx
    dec bx
    jne NextLine
    pop bx
    sub bp, bx
    ret
.endproc

;; Interrupt $10, AH = 9: writes a character, with its attribute, from a page's cursor on. The cursor stays.
;; In: AL = the character, BH = the page, or in mode 19 the background's color; BL = the attribute, or in the graphics
;;     modes the color, whose bit 7 asks for an exclusive or with what is there, but not in mode 19; CX = how many
.proc WriteWithAttribute
    call WriteHere
    jmp ReturnFromDisplay
.endproc

;; Does what <WriteWithAttribute> says, for <WriteString> too.
;; In: what <WriteWithAttribute> takes, DS = 0
.proc WriteHere
    mov ah, [DisplayMode]
    cmp ah, $11                         ; mode 17 has two colors, so all the planes are written
    jne HaveColor
    and bl, $80
    or bl, $3F

    ; AH's bits, twice: SI = the mode * 2.
    HaveColor:
    mov si, ax
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shl si, 1
    cs
    mov si, [si+MemoryKinds-VGA_BASE]
    shl si, 1
    cmp si, 5*2
    jae Done
    cs
    call word [si+WritesWithAttribute-VGA_BASE]
    Done:
    ret
.endproc

;; What writes a character with its attribute, by the kind of memory.
WritesWithAttribute:
    .word WriteHere::Done-VGA_BASE
    .word WriteText-VGA_BASE
    .word WriteInCga-VGA_BASE
    .word WriteInPlanes-VGA_BASE
    .word WriteInBytes-VGA_BASE

;; Writes a character and its attribute from a page's cursor on, in the text modes.
;; In: AL = the character, BL = the attribute, BH = the page, CX = how many, DS = 0
.proc WriteText
    call ChooseMemory

    mov ah, bl                          ; the attribute
    push ax
    push cx
    xor ch, ch
    mov cl, bh
    mov di, cx
    shl di, 1
    mov ax, [di+CursorPositions]
    mov bx, [PageLength]
    mov dx, [Columns]
    call FindTextPlace

    ; BX = the character and the attribute, DX = the status, for a CGA's 80 columns.
    pop cx
    pop bx
    mov dx, [CrtcPort]
    add dx, 6
    NextCharacter:
    test byte [EgaState], WAIT_FOR_RETRACE
    je Write
    WaitForPicture:
    in al, dx
    test al, 1
    jne WaitForPicture
    cli
    WaitForNoPicture:
    in al, dx
    test al, 1
    je WaitForNoPicture
    Write:
    mov ax, bx
    stosw
    sti
    loop NextCharacter
    ret
.endproc

;; Writes a character from page 0's cursor on in modes 4 to 6.
;; In: AL = the character, BL = the color, with bit 7 set for an exclusive or; CX = how many, DS = 0
.proc WriteInCga
    call ChooseMemory
    mov dh, [DisplayMode]
    xor ah, ah
    push ax
    mov ax, [CursorPositions]
    call FindCgaPlace
    mov di, ax
    pop ax
    cmp al, $80
    jae UpperHalf
    lds si, [FontVector]
    jmps HaveSet
    UpperHalf:
    sub al, $80
    lds si, [UpperFontVector]
    HaveSet:
    cmp dh, 6
    jb InColor
    call WriteInMode6
    jmps Done
    InColor:
    call WriteInColor
    Done:
    ret
.endproc

;; Writes a character in mode 6.
;; In: AX = the character, DS:SI = the shapes, ES:DI = the place, BL = bit 7 set for an exclusive or, CX = how many
.proc WriteInMode6
    shl ax, 1
    shl ax, 1
    shl ax, 1
    add si, ax

    ; Mode 6: a byte is a line, four pairs of an even one and an odd one.
    NextInMode6:
    push di
    push si
    mov dh, 4
    NextPair:
    lodsb
    test bl, $80
    jne Combine
    stosb
    lodsb
    WriteOddLine:
    es
    mov [di+$2000-1], al
    add di, 79                          ; the next even line: 80 bytes on, less the one just written
    dec dh
    jne NextPair
    pop si
    pop di
    inc di
    loop NextInMode6
    ret
    Combine:
    es
    xor al, [di]
    stosb
    lodsb
    es
    xor al, [di+$2000-1]
    jmps WriteOddLine
.endproc

;; Writes a character in modes 4 and 5.
;; In: AX = the character, DS:SI = the shapes, ES:DI = the place, not doubled; BL = the color, with bit 7 set for an
;;     exclusive or; CX = how many
.proc WriteInColor
    shl ax, 1
    shl ax, 1
    shl ax, 1
    add si, ax
    mov dl, bl
    shl di, 1

    ; BX = eight dots of the color.
    and bl, 3
    mov al, bl
    push cx
    mov cx, 3
    NextDot:
    shl al, 1
    shl al, 1
    or bl, al
    loop NextDot
    mov bh, bl
    pop cx
    NextInColor:
    push di
    push si
    mov dh, 4

    ; The even line.
    NextColorPair:
    lodsb
    call DoubleDots
    and ax, bx
    test dl, $80
    je WriteEvenLine
    es
    xor ah, [di]
    es
    xor al, [di+1]
    WriteEvenLine:
    es
    mov [di], ah
    es
    mov [di+1], al

    ; The odd one.
    lodsb
    call DoubleDots
    and ax, bx
    test dl, $80
    je WriteOddColors
    es
    xor ah, [di+$2000]
    es
    xor al, [di+$2001]
    WriteOddColors:
    es
    mov [di+$2000], ah
    es
    mov [di+$2001], al
    add di, 80
    dec dh
    jne NextColorPair
    pop si
    pop di
    inc di
    inc di
    loop NextInColor
    ret
.endproc

;; Makes two bits of each of a byte's, as modes 4 and 5 have two for a dot.
;; In: AL = the byte
;; Out: AX = the 16 bits
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc DoubleDots
    push dx
    push cx
    push bx
    sub dx, dx
    mov cx, 1

    ; A bit goes to its own place, moved up by the bits before it, and to the next one.
    NextBit:
    mov bx, ax
    and bx, cx
    or dx, bx
    shl ax, 1
    shl cx, 1
    mov bx, ax
    and bx, cx
    or dx, bx
    shl cx, 1
    jae NextBit
    mov ax, dx
    pop bx
    pop cx
    pop dx
    ret
.endproc

;; Writes a character from a page's cursor on in the modes with four planes.
;; In: AL = the character, BH = the page, BL = the color, with bit 7 set for an exclusive or; CX = how many, DS = 0
.proc WriteInPlanes
    xor ah, ah
    mul word [CharacterHeight]
    push ax
    mov si, bx

    ; BH's bits, twice: SI = the page * 2.
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shl si, 1
    mov ax, [si+CursorPositions]
    call FindPlanesPlace
    mov di, ax
    mov dx, PLANES_SEGMENT
    mov es, dx
    mov bp, [Columns]
    mov dx, [CharacterHeight]
    lds si, [FontVector]
    pop ax
    add si, ax
    call DrawInPlanes
    ret
.endproc

;; Draws a character in the planes, several times one after the other. Without the exclusive or, its place becomes all
;; zeros first.
;; In: DS:SI = the shape, ES:DI = the place, DX = the character's lines, BP = the bytes in a line, BL = the color, with
;;     bit 7 set for an exclusive or; CX = how many
.proc DrawInPlanes
    test bl, $80
    je Clear
    push dx
    mov dx, GraphicsController
    mov ax, XOR_WITH_MEMORY*256+WRITE_FUNCTION
    out dx, ax
    pop dx
    jmps Draw
    Clear:
    push di
    push dx
    mov dx, Sequencer
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    pop dx
    sub ax, ax
    push cx
    mov cx, dx
    NextZero:
    stosb
    add di, bp
    dec di
    loop NextZero
    pop cx
    pop di

    ; The planes of the color get the shape.
    Draw:
    push dx
    mov dx, Sequencer
    mov ah, bl
    mov al, MAP_MASK
    out dx, ax
    pop dx
    push di
    push bx
    push cx
    mov bx, dx
    mov cx, bp
    NextLine:
    mov al, [si]
    es
    mov ah, [di]                        ; the graphics controller takes what is there, for the exclusive or
    es
    mov [di], al
    inc si
    add di, cx
    dec bx
    jne NextLine
    pop cx
    pop bx
    sub si, dx
    pop di
    inc di
    loop DrawInPlanes
    mov dx, GraphicsController
    mov ax, WRITE_FUNCTION
    out dx, ax
    mov dl, <Sequencer
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    ret
.endproc

;; Writes a character from page 0's cursor on in mode 19.
;; In: AL = the character, BL = the color, BH = the background's color, CX = how many, DS = 0
.proc WriteInBytes
    mul byte [CharacterHeight]
    push ax
    push bx
    mov ax, [CursorPositions]
    call FindBytesPlace
    mov di, ax
    mov dx, PLANES_SEGMENT
    mov es, dx
    pop bx
    pop ax
    mov dx, [CharacterHeight]
    mov bp, [Columns]
    lds si, [FontVector]
    add si, ax
    NextCharacter:
    push bx
    push cx
    push di
    push si
    call DrawInBytes
    pop si
    pop di
    add di, 8
    pop cx
    pop bx
    loop NextCharacter
    ret
.endproc

;; Draws a character in mode 19.
;; In: DS:SI = the shape, ES:DI = the place, DX = the character's lines, BP = the columns in a line, BL = the color, BH
;;     = the background's
;; Keeps: BX, DX, BP, DS, ES
.proc DrawInBytes
    push dx
    push bp
    shl bp, 1
    shl bp, 1
    shl bp, 1
    cld
    NextLine:
    lodsb
    mov ah, al
    push di
    mov cx, 8
    NextDot:
    mov al, bl
    shl ah, 1
    jb HaveDot
    mov al, bh
    HaveDot:
    stosb
    loop NextDot
    pop di
    add di, bp
    dec dx
    jne NextLine
    pop bp
    pop dx
    ret
.endproc

;; Interrupt $10, AH = 10: writes a character from a page's cursor on, and leaves the attributes as they are. The cursor
;; stays.
;; In: AL = the character, BH = the page, or in mode 19 the background's color; BL = in the graphics modes the color,
;;     whose bit 7 asks for an exclusive or with what is there, but not in mode 19; CX = how many
.proc WriteCharacter
    call WriteAlone
    jmp ReturnFromDisplay
.endproc

;; Does what <WriteCharacter> says, for <WriteTerminal> too.
;; In: what <WriteCharacter> takes, DS = 0
.proc WriteAlone
    mov ah, [DisplayMode]

    ; AH's bits, twice: SI = the mode * 2.
    mov si, ax
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shr si, 1
    shl si, 1
    cs
    mov si, [si+MemoryKinds-VGA_BASE]
    shl si, 1
    cmp si, 5*2
    jae Done
    cs
    call word [si+WritesCharacter-VGA_BASE]
    Done:
    ret
.endproc

;; What writes a character, by the kind of memory.
WritesCharacter:
    .word WriteAlone::Done-VGA_BASE
    .word WriteTextAlone-VGA_BASE
    .word WriteInCga-VGA_BASE
    .word WriteInPlanes-VGA_BASE
    .word WriteInBytes-VGA_BASE

;; Writes a character from a page's cursor on in the text modes, and leaves the attributes as they are.
;; In: AL = the character, BH = the page, CX = how many, DS = 0
.proc WriteTextAlone
    call ChooseMemory
    push ax
    push cx
    xor ch, ch
    mov cl, bh
    mov di, cx
    shl di, 1
    mov ax, [di+CursorPositions]
    mov bx, [PageLength]
    mov dx, [Columns]
    call FindTextPlace

    ; BL = the character, DX = the status, for a CGA's 80 columns.
    pop cx
    pop bx
    mov dx, [CrtcPort]
    add dx, 6
    NextCharacter:
    test byte [EgaState], WAIT_FOR_RETRACE
    je Write
    WaitForPicture:
    in al, dx
    test al, 1
    jne WaitForPicture
    cli
    WaitForNoPicture:
    in al, dx
    test al, 1
    je WaitForNoPicture
    Write:
    mov al, bl
    stosb
    sti
    inc di
    loop NextCharacter
    ret
.endproc

;; Looks for a character's lines in a set of shapes.
;; In: SS:BP = the lines, ES:DI = the shapes, BX = the bytes of one, AX = the first one's number, DX = how many
;; Out: carry = set when it is there, AL = its number; or AL = 0; DS = SS
;; Keeps: BX, BP, ES
.proc RecognizeCharacter
    cld
    push ss
    pop ds
    mov si, bp
    NextCharacter:
    push si
    push di
    mov cx, bx
    rep
    cmpsb
    pop di
    pop si
    je Found
    inc ax
    add di, bx
    dec dx
    jne NextCharacter
    sub ax, ax
    clc
    ret
    Found:
    stc
    ret
.endproc

;; Puts the memory of the modes that a CGA or an MDA has too in ES.
;; In: DS = 0
;; Out: ES = $B800, or $B000 when the first display is a monochrome one; SI = the same, DI = the display's bits of
;;     <Equipment>
;; Keeps: AX, BX, CX, DX, BP, DS
.proc ChooseMemory
    mov si, $B800
    mov di, [Equipment]
    and di, DISPLAY_BITS
    cmp di, 48                          ; <DISPLAY_MONOCHROME>
    jne HaveSegment
    mov si, $B000
    HaveSegment:
    mov es, si
    ret
.endproc
