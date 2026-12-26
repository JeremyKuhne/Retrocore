; retrocore: style=strict

;; Reading and writing characters.

;; Finds the address of the character at a page's cursor, in the text modes.
;; In: BH = the page, DS = 0
;; Out: BX = the address, AX = the cursor's offset in its page, CX = 0
;; Keeps: DX, DI, BP, DS, ES
;; Also: FIND_POSITION (EGATR84)
.proc FindTextAddress
    mov cl, bh
    xor ch, ch
    mov si, cx
    shl si, 1
    mov ax, [si+CursorPositions]
    xor bx, bx
    jcxz HavePage
    NextPage:
    add bx, [PageLength]
    loop NextPage
    HavePage:
    call FindCharacter
    add bx, ax
    ret
.endproc

;; Makes a word of eight dots of a color, for modes 4 and 5.
;; In: BL = the color, 0 to 3
;; Out: BX = the dots
;; Keeps: CX, DX, SI, DI, BP, DS, ES
;; Also: S19 (EGATR84)
.proc ExpandColor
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
    ret
.endproc

;; Makes two bits of each of a byte's, as modes 4 and 5 have two for a dot.
;; In: AL = the byte
;; Out: AX = the 16 bits
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: S21 (EGATR84)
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

;; Finds the place of page 0's cursor in modes 4 to 6.
;; Out: AX = the offset of the character's first line, which modes 4 and 5 double
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: S26 (EGATR84)
.proc FindCgaCursor
    mov ax, [CursorPositions]
    ; Falls into <FindCgaPlace>.
.endproc

;; Finds a character's place in modes 4 to 6: each row has four even lines of <Columns> bytes, or twice that in modes 4
;; and 5, and the odd ones are elsewhere.
;; In: AH = the row, AL = the column
;; Out: AX = the offset of the character's first line, which modes 4 and 5 double
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: GRAPH_POSN (EGATR84)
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

;; Finds the place of a page's cursor in the EGA's own graphics modes.
;; In: BH = the page
;; Out: AX = the offset of the character's first line
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: GR_CUR (EGATR84)
.proc FindPlanesCursor
    push bx
    mov bl, bh
    sub bh, bh
    shl bx, 1
    mov ax, [bx+CursorPositions]
    pop bx
    ; Falls into <FindPlanesPlace>.
.endproc

;; Finds a character's place in the EGA's own graphics modes.
;; In: BH = the page, AH = the row, AL = the column
;; Out: AX = the offset of the character's first line
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
;; Also: GRX_PSN (EGATR84)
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

;; Puts the memory of the modes that a CGA or an MDA has too in ES.
;; Out: ES = $B800, or $B000 when the first display is a monochrome one; SI = the same
;; Keeps: AX, BX, CX, DX, BP, DS
;; Also: MK_ES (EGATR84)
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

;; Reads the character at a page's cursor, in the text modes. It ends <ReadCharacter>.
;; In: BH = the page
;; Out: AL = the character, AH = its attribute
;; Also: READ_AC_CURRENT (EGATR84)
.proc ReadText
    call ChooseMemory
    call FindTextAddress
    mov si, bx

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
    jmp ReturnFromDisplay
.endproc

;; Reads eight dots of modes 4 and 5 as a character's line: a dot of any color but 0 is a 1.
;; In: DS:SI = the two bytes, SS:BP = where the line goes
;; Out: BP = the next byte
;; Keeps: BX, SI, DI, DS, ES
;; Also: S23 (EGATR84)
.proc ReadColorByte
    mov ah, [si]
    mov al, [si+1]
    mov cx, $C000                       ; a dot's two bits, the leftmost first
    mov dl, 0
    NextDot:
    test cx, ax
    clc                                 ; neither mov nor je changes flags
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

;; Reads the character at page 0's cursor in modes 4 to 6, by comparing its dots with the shapes of all 256. It ends
;; <ReadCharacter>.
;; Out: AL = the character, or 0 when nothing is like it
;; Also: GRAPHICS_READ (EGATR84)
.proc ReadCgaCharacter
    call ChooseMemory
    call FindCgaCursor
    mov si, ax

    ; The dots go on the stack.
    sub sp, 8
    mov bp, sp
    cmp byte [DisplayMode], 6
    push es
    pop ds
    jb TwoBitDots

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
    jmps Compare
    nop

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

    ; The first 128 shapes are at <FontVector>, the others at <UpperFontVector>, if there are any.
    Compare:
    push ds
    call SetDataSegment
    les di, [FontVector]
    pop ds
    sub bp, 8
    mov si, bp
    cld
    mov al, 0
    CompareHalf:
    push ss
    pop ds
    mov dx, $0080                       ; 128 characters
    NextCharacter:
    push si
    push di
    mov cx, 8
    rep
    cmpsb
    pop di
    pop si
    je Done
    inc al
    add di, 8
    dec dx
    jne NextCharacter
    cmp al, 0                           ; 0 when all have been looked at
    je Done
    call SetDataSegment
    les di, [UpperFontVector]
    mov ax, es
    or ax, di
    je Done
    mov al, $80                         ; the second half, from character 128
    jmps CompareHalf
    Done:
    add sp, 8
    jmp ReturnFromDisplay
.endproc

;; Goes to <ReadText>, for the jumps in <ReadCharacter>.
;; Also: AH8S (EGATR84)
.proc ToReadText
    jmp ReadText
.endproc

;; Interrupt $10, AH = 8: reads the character at a page's cursor.
;; In: BH = the page
;; Out: AL = the character, or 0 when no shape is like the dots; AH = the attribute in the text modes
;; Also: AH8 (EGATR84)
.proc ReadCharacter
    mov ah, [DisplayMode]
    cmp ah, 7
    je ToReadText
    cmp ah, 3
    jbe ToReadText
    cmp ah, 6
    ja Planes
    jmp ReadCgaCharacter
    Planes:
    cmp ah, $0F
    jb ReadPlanes
    call HasLargeMemory
    jb ReadPlanes
    jmps ReadPairedPlanes

    ; Nothing comes here. It would give 0 for modes 8 to 12, which don't exist.
    cmp ah, $0D
    jae ReadPlanes
    mov al, 0
    jmp ReturnFromDisplay
.endproc

;; Reads the character at a page's cursor in modes 15 and 16 with 64K, where a plane is a pair, by comparing its dots
;; with the shapes. It ends <ReadCharacter>.
;; In: BH = the page
;; Out: AL = the character, or 0 when nothing is like it
;; Also: GRX_RD1 (EGATR84)
.proc ReadPairedPlanes
    mov dx, PLANES_SEGMENT
    mov es, dx
    call FindPlanesCursor

    ; The dots go on the stack.
    mov si, ax
    mov bx, [CharacterHeight]
    sub sp, bx
    mov bp, sp
    push bx

    ; The planes to look at: 0 and 2 at an even address, 1 and 3 at an odd one.
    and al, 1
    mov cl, al
    mov al, 5
    shl al, cl
    mov ah, COMPARED_PLANES
    mov dh, EGA_PORTS
    mov dl, <GraphicsController
    call OutIndexed

    ; Read mode 1: a bit is 1 for a dot of color 0, so its inverse is the shape.
    mov ax, GRAPHICS_MODE*256+$18
    call OutIndexed
    NextLine:
    es
    mov al, [si]
    not al
    mov [bp+0], al
    inc bp
    add si, [Columns]
    dec bx
    jne NextLine
    pop bx
    mov ax, GRAPHICS_MODE*256+$10
    jmps RecognizeCharacter
    nop
    ; Falls into <ReadPlanes>.
.endproc

;; Reads the character at a page's cursor in the EGA's own graphics modes, by comparing its dots with the shapes. It
;; ends <ReadCharacter>.
;; In: BH = the page
;; Out: AL = the character, or 0 when nothing is like it
;; Also: GRX_RD2 (EGATR84)
.proc ReadPlanes
    mov dx, PLANES_SEGMENT
    mov es, dx
    call FindPlanesCursor

    ; The dots go on the stack, 1 for any color but 0.
    mov si, ax
    mov bx, [CharacterHeight]
    sub sp, bx
    mov bp, sp
    mov dh, EGA_PORTS
    mov dl, <GraphicsController
    mov ax, GRAPHICS_MODE*256+8
    call OutIndexed
    push bx
    NextLine:
    es
    mov al, [si]
    not al
    mov [bp+0], al
    inc bp
    add si, [Columns]
    dec bx
    jne NextLine
    pop bx
    mov ax, GRAPHICS_MODE*256+0
    ; Falls into <RecognizeCharacter>.
.endproc

;; Looks for a shape in the set at <FontVector>, for <ReadPlanes> and <ReadPairedPlanes>, and ends the service.
;; In: AX and DX = what <OutIndexed> writes to end read mode 1, BX = the character's lines, which are the last BX bytes
;;     on the stack, BP = the byte after them, DS = 0
;; Out: AL = the character, or 0 when nothing is like it
;; Also: GRX_RECG (EGATR84)
.proc RecognizeCharacter
    call OutIndexed
    les di, [FontVector]
    sub bp, bx
    mov si, bp
    cld
    mov al, 0
    push ss
    pop ds
    mov dx, $0100                       ; 256 characters
    NextCharacter:
    push si
    push di
    mov cx, bx
    rep
    cmpsb
    pop di
    pop si
    je Found
    inc al
    add di, bx
    dec dx
    jne NextCharacter
    Found:
    add sp, bx
    jmp ReturnFromDisplay
.endproc

;; Interrupt $10, AH = 9: writes a character, with its attribute, from a page's cursor on. The cursor stays.
;; In: AL = the character, BH = the page, BL = the attribute, or in the graphics modes the color, with bit 7 set for an
;;     exclusive or with what is there; CX = how many
;; Also: AH9 (EGATR84)
.proc WriteWithAttribute
    call SetDataSegment
    mov ah, [DisplayMode]
    cmp ah, 4
    jb Text
    cmp ah, 7
    je Text
    jmps WriteInGraphics
    nop
    Text:
    call ChooseMemory

    ; BX = the character and the attribute, DX = the status, for a CGA's 80 columns.
    mov ah, bl
    push ax
    push cx
    call FindTextAddress
    mov di, bx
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
    jmp ReturnFromDisplay
.endproc

;; Interrupt $10, AH = 10: writes a character from a page's cursor on, and leaves the attributes as they are. The cursor
;; stays.
;; In: AL = the character, BH = the page, BL = in the graphics modes the color, with bit 7 set for an exclusive or with
;;     what is there; CX = how many
;; Also: AHA (EGATR84)
.proc WriteCharacter
    call SetDataSegment
    mov ah, [DisplayMode]
    cmp ah, 4
    jb Text
    cmp ah, 7
    je Text
    jmps WriteInGraphics
    nop
    Text:
    call ChooseMemory
    push ax
    push cx
    call FindTextAddress
    mov di, bx
    pop cx

    ; BL = the character, DX = the status, for a CGA's 80 columns.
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
    jmp ReturnFromDisplay
.endproc

;; Writes a character in the graphics modes. It ends <WriteWithAttribute> and <WriteCharacter>.
;; In: AH = the mode, AL = the character, BH = the page, BL = the color, with bit 7 set for an exclusive or; CX = how
;;     many, DS = 0
;; Also: GRAPHICS_WRITE (EGATR84)
.proc WriteInGraphics
    cmp ah, 7
    jb CgaModes
    jmp WriteInPlanes

    ; Modes 4 to 6 always use page 0. SI = the shape: the first 128 are at <FontVector>, the others at
    ; <UpperFontVector>.
    CgaModes:
    call ChooseMemory
    mov ah, 0
    push ax
    call FindCgaCursor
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
    shl ax, 1
    shl ax, 1
    shl ax, 1
    add si, ax
    push ds
    call SetDataSegment
    cmp byte [DisplayMode], 6
    pop ds
    jb TwoBitDots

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
    jmp ReturnFromDisplay
    Combine:
    es
    xor al, [di]
    stosb
    lodsb
    es
    xor al, [di+$2000-1]
    jmps WriteOddLine

    ; Modes 4 and 5: a character is two bytes wide, and BX has its color in all eight dots.
    TwoBitDots:
    mov dl, bl
    shl di, 1
    call ExpandColor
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
    jmp ReturnFromDisplay
.endproc

;; Writes a character in the EGA's own graphics modes. It ends <WriteInGraphics>.
;; In: AH = the mode, AL = the character, BH = the page, BL = the color, with bit 7 set for an exclusive or; CX = how
;;     many, DS = 0
;; Also: GRX_WRT (EGATR84)
.proc WriteInPlanes
    cmp ah, $0F
    jb HaveColor
    call HasLargeMemory
    jb HaveColor

    ; Modes 15 and 16 with 64K have only bits 0 and 2 of a color. Each goes to both planes of its pair.
    and bl, $85
    mov ah, bl
    shl ah, 1
    or bl, ah

    ; SI = the shape, DI = the place, BP = the lines.
    HaveColor:
    sub ah, ah
    mul word [CharacterHeight]
    push ax
    call FindPlanesCursor
    mov di, ax
    mov bp, [CharacterHeight]
    mov dx, PLANES_SEGMENT
    mov es, dx
    lds si, [FontVector]
    pop ax
    add si, ax
    mov dh, EGA_PORTS
    NextCharacter:
    test bl, $80
    je Replace
    mov dl, <GraphicsController
    mov ax, WRITE_FUNCTION*256+XOR_WITH_MEMORY
    call OutIndexed
    jmps WriteShape
    nop

    ; The character's place gets color 0 first.
    Replace:
    push di
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+$0F
    call OutIndexed
    sub ax, ax
    push cx
    mov cx, bp
    push ds
    call SetDataSegment
    ClearNext:
    stosb
    add di, [Columns]
    dec di
    loop ClearNext
    pop ds
    pop cx
    pop di

    ; The shape in the color's planes.
    WriteShape:
    mov dl, <Sequencer
    mov ah, MAP_MASK
    mov al, bl
    call OutIndexed
    push di
    push bx
    push cx
    mov bx, bp
    push ds
    call SetDataSegment
    mov cx, [Columns]
    pop ds
    NextLine:
    mov al, [si]
    es
    mov ah, [di]                        ; the graphics controllers take what is there, for the exclusive or
    es
    mov [di], al
    inc si
    add di, cx
    dec bx
    jne NextLine
    pop cx
    pop bx
    sub si, bp
    pop di
    inc di
    loop NextCharacter
    mov dl, <GraphicsController
    mov ax, WRITE_FUNCTION*256+0
    call OutIndexed
    mov dl, <Sequencer
    mov ax, MAP_MASK*256+$0F
    call OutIndexed
    jmp ReturnFromDisplay
.endproc
