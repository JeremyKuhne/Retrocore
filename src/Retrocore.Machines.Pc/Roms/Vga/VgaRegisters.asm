; retrocore: style=strict

;; The modes' values and the characters' shapes, and all of the VGA's registers read or written at once.

;; Finds a mode's values.
;; In: ES:BX = the table with the values, like <ModeTables>; AH = the mode, AL = its lines, as <FindTextLines> gives
;;     them
;; Out: ES:BX = the mode's <VALUES_SIZE> bytes
;; Keeps: AX, CX, DX, SI, DI, BP, DS, ES
.proc FindModeValues
    push bp
    push ax
    push ax
    mov bp, ModesByLines-VGA_BASE
    and ax, $000F
    shl ax, 1
    add bp, ax
    cs
    mov bp, [bp+0]
    pop ax
    xchg al, ah
    xor ah, ah
    shl ax, 1
    add bp, ax
    cs
    mov bp, [bp+0]
    sub bp, ModeTables-VGA_BASE
    add bx, bp
    pop ax
    pop bp
    ret
.endproc

;; Finds the ROM's characters for a text mode.
;; In: AH = the mode, AL = its lines, as <FindTextLines> gives them; BL = the block
;; Out: CS:BP = DS:BP = the shapes, BH = the bytes of one, BL = the block, with bit 7 set when others for 9 dots,
;;     which come after them, are to be loaded too; CX = 256, DX = 0, DS = <VGA_SEGMENT>
;; Keeps: AX, SI, DI, ES
.proc FindTextFont
    cmp al, 0
    je For200
    cmp al, 2
    je For400
    mov bp, TallFont-VGA_BASE
    mov bh, $0E
    cmp ah, 7
    jne HaveFont
    or bl, $80
    jmps HaveFont
    For200:
    mov bp, SmallFont-VGA_BASE
    mov bh, 8
    jmps HaveFont
    For400:
    mov bp, TextFont-VGA_BASE
    mov bh, $10
    or bl, $80
    HaveFont:
    mov cx, $0100
    mov dx, 0
    push cs
    pop ds
    ret
.endproc

;; The high bytes of the addresses in plane 2 where the blocks of characters start. The EGA had the first four.
BlockAddresses:
    .byte $00, $40, $80, $C0, $20, $60, $A0, $E0

;; Copies characters' shapes to plane 2, where each has 32 bytes. The planes must be as <OpenFonts> leaves them.
;; In: DS:BP = the shapes, AX = <PLANES_SEGMENT>, BH = the bytes of one, BL = the block, and bit 7 set when a list for 9
;;     dots comes after them; CX = how many, DX = the first character
;; Out: CX = 0, ES = <PLANES_SEGMENT>
;; Keeps: BX, DS
.proc LoadCharacters
    push cx
    mov cl, 5
    shl dx, cl
    pop cx
    mov es, ax
    mov di, dx
    mov si, bx
    and si, $0007
    cs
    mov dh, [si+BlockAddresses-VGA_BASE]
    xor dl, dl
    add di, dx
    mov si, bp
    mov bp, dx
    mov al, bh
    sub ah, ah
    jcxz Loaded
    NextCharacter:
    push cx
    mov cx, ax
    rep
    movsb
    sub di, ax
    add di, 32
    pop cx
    loop NextCharacter

    ; Shapes of single characters for 9 dots, after their numbers, until a number 0.
    Loaded:
    test bl, $80
    je Done
    NextWide:
    mov dl, [si]
    or dl, dl
    je Done
    xor dh, dh

    ; DX = the character's place.
    push cx
    mov cl, 5
    shl dx, cl
    pop cx
    add dx, bp
    mov di, dx
    inc si
    mov cx, ax
    rep
    movsb
    sub di, ax
    add di, 32
    jmps NextWide
    Done:
    ret
.endproc

;; Finds the ROM's characters for a graphics mode.
;; In: AH = the mode
;; Out: AX = the shapes' offset in <VGA_SEGMENT>, or $FFFF for a text mode
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc LoadGraphicsFont
    push si
    xchg al, ah
    xor ah, ah
    mov si, ax
    cs
    mov al, [si+GraphicsFonts-VGA_BASE]
    mov si, ax
    shl si, 1
    cs
    mov ax, [si+FontAddresses-VGA_BASE]
    pop si
    ret
.endproc

;; The sets of characters for the graphics modes: none, and those of 8, 14 and 16 lines.
FontAddresses:
    .word $FFFF
    .word SmallFont-VGA_BASE
    .word TallFont-VGA_BASE
    .word TextFont-VGA_BASE

;; Which of <FontAddresses> the modes from 0 to $13 have: 0 for a text mode.
GraphicsFonts:
    .byte 0, 0, 0, 0, 1, 1, 1, 0
    .byte 3, 1, 1, 1, 1, 1, 1, 2
    .byte 2, 3, 3, 1

;; Tells whether a mode is a text mode.
;; In: AH = the mode
;; Out: zero = 1 when it is
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc IsTextMode
    push ax
    push si
    xchg al, ah
    xor ah, ah
    mov si, ax
    cs
    cmp byte [si+GraphicsFonts-VGA_BASE], 0
    pop si
    pop ax
    ret
.endproc

;; Saves all registers but the converters' and <COLOR_PAGE>, and what the planes gave the graphics controller last.
;; In: ES:BX = where they go, DI = the CRT controller's first port, DS = <PLANES_SEGMENT>
.proc SaveRegisters
    call SaveRegisterNumbers
    call SaveRegisterValues
    call SaveLatches
    mov dx, di
    add dl, 6
    add bx, 35                          ; <VALUES_ATTRIBUTES>
    mov bp, 1
    call ReadPalette
    ret
.endproc

;; Saves the converters' state, mask and 256 colors.
;; In: ES:BX = where they go, DI = the CRT controller's first port, DS = 0
.proc SaveColors
    call SaveColorState
    mov cx, 256
    xor di, di
    add bx, 3
    call ReadColors
    ret
.endproc

;; Saves which color the converters are at, and the mask.
;;
;; <COLOR_PAGE> goes to byte 65, where <SaveColors> then puts the blue of color 20. The picture is off afterwards.
;; In: ES:BX = where they go, DI = the CRT controller's first port, DS = 0
;; Keeps: BX, CX, SI, DI, BP, DS, ES
.proc SaveColorState
    mov dx, di
    add dl, 6
    in al, dx
    mov dl, <AttributeController
    mov al, COLOR_PAGE
    pushf
    cli
    out dx, al
    inc dx
    in al, dx
    popf
    es
    mov [bx+65], al
    mov dx, ColorReadIndex
    in al, dx
    and al, 1                           ; 1 when the last number was one to read from
    es
    mov [bx], al
    xchg al, ah

    ; The number has gone on by one when a color was read.
    mov dx, ColorWriteIndex
    in al, dx
    or ah, ah
    je HaveNumber
    dec al
    HaveNumber:
    es
    mov [bx+1], al
    mov dx, ColorMask
    in al, dx
    es
    mov [bx+2], al
    ret
.endproc

;; Saves the registers' values in the order of a mode's values, except the palette's and the border's, and
;; <SAVED_FEATURES>.
;; In: ES:BX = where they go, DI = the CRT controller's first port
;; Keeps: BX, SI, DI, BP, DS, ES
.proc SaveRegisterValues
    push bx
    mov dx, Sequencer
    add bx, 5                           ; <VALUES_SEQUENCER>
    mov cx, 4
    mov al, 1
    call ReadRegisters
    pop bx
    mov dl, <MiscellaneousState
    in al, dx
    es
    mov [bx+VALUES_SEQUENCER+4], al
    mov dl, <FeatureState
    in al, dx
    es
    mov [bx+SAVED_FEATURES], al
    mov dx, di
    push bx
    add bx, 10                          ; <VALUES_CRTC>
    mov cx, 25
    xor al, al
    call ReadRegisters
    pop bx
    mov dx, di
    add dl, 6
    pushf
    cli
    in al, dx
    push dx
    mov dl, <AttributeController
    mov al, ATTRIBUTE_MODE
    out dx, al
    inc dx
    in al, dx
    es
    mov [bx+VALUES_ATTRIBUTES+ATTRIBUTE_MODE], al
    pop dx
    in al, dx
    push dx
    mov dl, <AttributeController
    mov al, COLOR_PLANES
    out dx, al
    inc dx
    in al, dx
    es
    mov [bx+VALUES_ATTRIBUTES+COLOR_PLANES], al
    pop dx
    in al, dx
    mov dl, <AttributeController
    mov al, DOT_PANNING
    out dx, al
    inc dx
    in al, dx
    popf
    es
    mov [bx+VALUES_ATTRIBUTES+DOT_PANNING], al
    push bx
    mov dl, <GraphicsController
    add bx, 55                          ; <VALUES_GRAPHICS>
    mov cx, 9
    xor al, al
    call ReadRegisters
    pop bx
    ret
.endproc

;; Saves which register each controller is at, and the CRT controller's port.
;; In: ES:BX = where they go, DI = the CRT controller's first port
;; Keeps: BX, CX, SI, DI, BP, DS, ES
.proc SaveRegisterNumbers
    es
    mov [bx+SAVED_PORT], di
    mov dx, Sequencer
    in al, dx
    es
    mov [bx], al
    mov dx, ColorCrtc                   ; also with the monochrome ports, where this isn't the VGA's
    in al, dx
    es
    mov [bx+1], al
    mov dx, GraphicsController
    in al, dx
    es
    mov [bx+2], al
    mov dx, di
    add dl, 6
    in al, dx
    mov dx, AttributeController
    in al, dx
    es
    mov [bx+3], al
    ret
.endproc

;; Saves the four bytes that the graphics controller has from the planes' last read. It writes them to the last byte of
;; the planes and reads that from each plane.
;; In: ES:BX = the saved registers' place, DS = <PLANES_SEGMENT>
;; Keeps: BX, CX, DI, BP, DS, ES
.proc SaveLatches
    mov dx, Sequencer
    mov al, MAP_MASK
    pushf
    cli
    out dx, al
    inc dx
    in al, dx
    dec dx
    push ax
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    mov al, MEMORY_MODE
    out dx, al
    inc dx
    in al, dx
    dec dx
    push ax
    mov ax, 7*256+MEMORY_MODE
    out dx, ax
    mov dl, <GraphicsController
    mov al, GRAPHICS_WINDOW
    out dx, al
    inc dx
    in al, dx
    dec dx
    push ax
    mov ax, 4*256+GRAPHICS_WINDOW
    out dx, ax
    mov al, GRAPHICS_MODE
    out dx, al
    inc dx
    in al, dx
    dec dx
    push ax
    mov ax, 1*256+GRAPHICS_MODE
    out dx, ax
    mov al, READ_PLANE
    out dx, al
    inc dx
    in al, dx
    dec dx
    push ax
    mov si, $FFFF
    mov byte [si], 0                    ; in write mode 1, any byte writes the four
    mov ax, READ_PLANE
    out dx, ax
    mov al, [si]
    es
    mov [bx+SAVED_LATCHES], al
    mov ax, 1*256+READ_PLANE
    out dx, ax
    mov al, [si]
    es
    mov [bx+SAVED_LATCHES+1], al
    mov ax, 2*256+READ_PLANE
    out dx, ax
    mov al, [si]
    es
    mov [bx+SAVED_LATCHES+2], al
    mov ax, 3*256+READ_PLANE
    out dx, ax
    mov al, [si]
    es
    mov [bx+SAVED_LATCHES+3], al

    ; The registers that this changed.
    pop ax
    xchg al, ah
    mov al, READ_PLANE
    out dx, ax
    pop ax
    xchg al, ah
    mov al, GRAPHICS_MODE
    out dx, ax
    pop ax
    xchg al, ah
    mov al, GRAPHICS_WINDOW
    out dx, ax
    mov dl, <Sequencer
    pop ax
    xchg al, ah
    mov al, MEMORY_MODE
    out dx, ax
    pop ax
    xchg al, ah
    mov al, MAP_MASK
    out dx, ax
    popf
    ret
.endproc

;; Reads registers that follow one another.
;; In: AL = the first one, CX = how many, DX = the controller's first port, ES:BX = where they go
;; Out: AL = the register after them, BX = the byte after them, CX = 0
;; Keeps: DX, SI, DI, BP, DS, ES
.proc ReadRegisters
    pushf
    cli
    out dx, al
    inc dx
    push ax
    in al, dx
    es
    mov [bx], al
    pop ax
    popf
    dec dx
    inc al
    inc bx
    dec cx
    jne ReadRegisters
    ret
.endproc

;; Puts back what <SaveRegisters> saved.
;; In: ES:BX = what was saved, DS = <PLANES_SEGMENT>
.proc RestoreRegisters
    call RestoreLatches
    es
    mov di, [bx+SAVED_PORT]
    call WriteValues
    mov dx, di
    add dl, 6
    es
    mov al, [bx+SAVED_FEATURES]
    out dx, al
    push bx
    add bx, 35                          ; <VALUES_ATTRIBUTES>
    mov cx, 16
    xor di, di
    mov bp, 1
    call WritePalette
    pop bx
    call RestoreRegisterNumbers
    ret
.endproc

;; Puts back what <SaveColors> saved.
;; In: ES:BX = what was saved, DI = the CRT controller's first port
.proc RestoreColors
    es
    mov al, [bx+2]
    mov dx, ColorMask
    out dx, al
    push di
    mov cx, 256
    xor di, di
    push bx
    add bx, 3
    mov dx, 0
    call WriteColors
    pop bx
    pop di
    call RestoreColorState
    ret
.endproc

;; Puts back which color the converters are at.
;;
;; <COLOR_PAGE> isn't written. The word that should do it goes to <AttributeController> and the port after it, which is
;; only for reading, and its value is the byte that says whether the color is one to read or to write. The attribute
;; controller is left at that register's number, without <PICTURE_ON>, so the picture is off.
;; In: ES:BX = what was saved, DI = the CRT controller's first port
;; Keeps: BX, CX, SI, DI, BP, DS, ES
.proc RestoreColorState
    mov dx, di
    add dl, 6
    in al, dx
    mov dl, <AttributeController
    es
    mov ah, [bx]
    mov al, COLOR_PAGE
    out dx, ax
    es
    mov al, [bx+1]
    es
    mov ah, [bx]
    or ah, ah
    je ToWrite
    mov dx, ColorReadIndex
    out dx, al
    jmps Done
    ToWrite:
    mov dx, ColorWriteIndex
    out dx, al
    Done:
    ret
.endproc

;; Writes a mode's values to all registers, but not the palette and the border's color. The screen is off until
;; something sets <PICTURE_ON>.
;; In: ES:BX = the values, DI = the CRT controller's first port
;; Out: DX = the status port
;; Keeps: BX, SI, DI, BP, DS, ES
.proc WriteValues
    mov dx, Sequencer
    mov ax, 1*256+SEQUENCER_RESET       ; the sequencer stands still
    pushf
    cli
    out dx, ax
    push bx
    add bx, 5                           ; <VALUES_SEQUENCER>
    mov cx, 4
    mov al, 1
    call WriteRegisters
    pop bx
    mov dl, <MiscellaneousOutput
    es
    mov al, [bx+VALUES_SEQUENCER+4]
    out dx, al
    mov dl, <Sequencer
    mov ax, 3*256+SEQUENCER_RESET
    out dx, ax
    popf
    mov dx, di
    mov al, CRTC_RETRACE_END
    xor ah, ah                          ; takes the protection from the first registers
    out dx, ax
    push bx
    add bx, 10                          ; <VALUES_CRTC>
    mov cx, 25
    xor al, al
    call WriteRegisters
    pop bx
    mov dx, di
    add dl, 6
    push dx
    pushf
    cli
    in al, dx
    mov dl, <AttributeController
    mov al, ATTRIBUTE_MODE
    out dx, al
    es
    mov al, [bx+VALUES_ATTRIBUTES+ATTRIBUTE_MODE]
    out dx, al
    mov al, COLOR_PLANES
    out dx, al
    es
    mov al, [bx+VALUES_ATTRIBUTES+COLOR_PLANES]
    out dx, al
    mov al, DOT_PANNING
    out dx, al
    es
    mov al, [bx+VALUES_ATTRIBUTES+DOT_PANNING]
    out dx, al
    popf
    push bx
    mov dl, <GraphicsController
    add bx, 55                          ; <VALUES_GRAPHICS>
    mov cx, 9
    xor al, al
    call WriteRegisters
    pop bx
    pop dx
    ret
.endproc

;; Puts back which register each controller was at.
;; In: ES:BX = what <SaveRegisters> saved
;; Keeps: BX, CX, SI, DI, BP, DS, ES
.proc RestoreRegisterNumbers
    mov dx, Sequencer
    es
    mov al, [bx]
    out dx, al
    mov dx, ColorCrtc
    es
    mov al, [bx+1]
    out dx, al
    mov dx, GraphicsController
    es
    mov al, [bx+2]
    out dx, al
    es
    mov dx, [bx+SAVED_PORT]
    add dl, 6
    in al, dx
    mov dx, AttributeController
    es
    mov al, [bx+3]
    out dx, al
    ret
.endproc

;; Gives the graphics controller the four bytes back that it had from the planes: writes them to the last byte of the
;; planes, and reads it.
;;
;; The planes should be 0 to 3 in turn, but the masks are 0, 1, 2 and 4: the first byte goes to none, the others to the
;; plane before theirs, and plane 3 gives what it had there.
;; In: ES:BX = what <SaveRegisters> saved, DS = <PLANES_SEGMENT>
;; Keeps: BX, CX, DI, BP, DS, ES
.proc RestoreLatches
    mov dx, Sequencer
    mov ax, 7*256+MEMORY_MODE
    out dx, ax
    mov dl, <GraphicsController
    mov ax, 4*256+GRAPHICS_WINDOW
    out dx, ax
    mov ax, GRAPHICS_MODE
    out dx, ax
    mov si, $FFFF
    mov dl, <Sequencer
    mov ax, MAP_MASK                    ; no plane
    out dx, ax
    es
    mov al, [bx+SAVED_LATCHES]
    mov [si], al
    mov ax, 1*256+MAP_MASK
    out dx, ax
    es
    mov al, [bx+SAVED_LATCHES+1]
    mov [si], al
    mov ax, 2*256+MAP_MASK
    out dx, ax
    es
    mov al, [bx+SAVED_LATCHES+2]
    mov [si], al
    mov ax, 4*256+MAP_MASK
    out dx, ax
    es
    mov al, [bx+SAVED_LATCHES+3]
    mov [si], al
    mov ax, $0F*256+MAP_MASK
    out dx, ax
    mov al, [si]
    ret
.endproc

;; Writes registers that follow one another.
;; In: AL = the first one, CX = how many, DX = the controller's first port, ES:BX = the values
;; Out: AL = the register after them, BX = the byte after them, CX = 0
;; Keeps: DX, SI, DI, BP, DS, ES
.proc WriteRegisters
    es
    mov ah, [bx]
    out dx, ax
    inc al
    inc bx
    dec cx
    jne WriteRegisters
    ret
.endproc

;; Lets the processor use plane 2, where the text modes' characters are, at <PLANES_SEGMENT>, and turns the picture off.
;; In: CX = <CrtcPort>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc OpenFonts
    push ax
    push dx
    mov dx, Sequencer
    mov ax, 4*256+MAP_MASK
    out dx, ax
    mov ax, 7*256+MEMORY_MODE
    out dx, ax
    mov dl, <GraphicsController
    mov ax, GRAPHICS_MODE
    out dx, ax
    mov ax, 4*256+GRAPHICS_WINDOW
    out dx, ax
    mov ax, 2*256+READ_PLANE
    out dx, ax
    mov dx, cx                          ; the status port
    and dl, $F0
    or dl, $0A
    in al, dx
    mov dl, <AttributeController
    mov al, 0
    out dx, al
    pop dx
    pop ax
    ret
.endproc

;; Gives the planes back to the text modes after <OpenFonts>.
;; In: CX = <CrtcPort>
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc CloseFonts
    push ax
    push dx
    mov dx, Sequencer
    mov ax, 3*256+MAP_MASK
    out dx, ax
    mov ax, 3*256+MEMORY_MODE
    out dx, ax
    mov dl, <GraphicsController
    mov ax, $10*256+GRAPHICS_MODE
    out dx, ax
    mov al, GRAPHICS_WINDOW
    mov ah, $0A                         ; $B0000
    cmp cx, MonochromeCrtc
    je HaveWindow
    mov ah, $0E                         ; $B8000
    HaveWindow:
    out dx, ax
    mov ax, READ_PLANE
    out dx, ax
    pop dx
    pop ax
    ret
.endproc

;; Chooses the blocks of plane 2 that the text's characters come from.
;; In: BL = what goes to <CHARACTER_BLOCKS>
;; Out: AL = <CHARACTER_BLOCKS>, AH = BL, DX = <Sequencer>
;; Keeps: BX, CX, SI, DI, BP, DS, ES
.proc ChooseBlocks
    mov dx, Sequencer
    mov al, CHARACTER_BLOCKS
    mov ah, bl
    out dx, ax
    ret
.endproc

;; Looks for a mode in a list that ends with $FF, as the tables that a program gives have.
;; In: AH = the mode, ES:BX = the table, SI = where the list starts in it
;; Out: carry = clear when the mode is there
;; Keeps: AH, BX, CX, DX, DI, BP, DS, ES
.proc FindModeInList
    es
    mov al, [bx+si]
    cmp al, $FF                         ; the end
    je NotThere
    cmp al, ah
    je Found
    inc si
    jmps FindModeInList
    NotThere:
    stc
    ret
    Found:
    clc
    ret
.endproc

;; Turns the picture on or off by the sequencer, without touching the rest of its register.
;; In: AH = <SHOW_PICTURE> or <HIDE_PICTURE>; other bits have no effect
;; Out: AH = what the register was, whose bit 5 puts the picture back as it was; DX = <Sequencer>
;; Keeps: BX, CX, SI, DI, BP, DS, ES
.proc SetPicture
    mov dx, Sequencer
    mov al, CLOCKING_MODE
    out dx, al
    inc dx
    in al, dx
    push ax
    and ax, HIDE_PICTURE*256+(<~HIDE_PICTURE)
    or ah, al
    dec dx
    mov al, CLOCKING_MODE
    out dx, ax
    pop ax
    xchg al, ah
    ret
.endproc
