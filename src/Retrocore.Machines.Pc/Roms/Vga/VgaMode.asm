; retrocore: style=strict

;; Interrupt $10's AH = 0: setting a mode.

;; Interrupt $10, AH = 0: sets a mode, on the VGA or on the other adapter. The first display in <Equipment> says which.
;; When it isn't one that the VGA's ports are for, the mode is the other adapter's, and goes to the PC's own services. A
;; VGA that is alone goes to the other ports when the mode needs them.
;;
;; A program can give a font, a second font, a palette and colors for some modes by <SaveTable>, and the mode gets them
;; here.
;; In: AL = the mode, with bit 7 set to keep what is in the memory
.proc SetMode
    ; A mode above $13 is refused, with bit 7 or without.
    push ax
    and al, $7F
    cmp al, $13
    pop ax
    ja Refuse
    push ax
    and al, MEMORY_KEPT
    and byte [EgaState], <~MEMORY_KEPT

    ; Bit 7 stays in <EgaState>.
    or [EgaState], al
    pop ax

    ; The mode that is set already has the right ports.
    and al, <~MEMORY_KEPT
    cmp al, [DisplayMode]
    jne AnotherMode
    jmp HavePorts
    Refuse:
    jmp ReturnFromDisplay

    ; With a second adapter, each keeps its ports.
    AnotherMode:
    test byte [VgaState], ONLY_ADAPTER
    jne MayMove
    jmp HavePorts

    ; BL = the switches for after the change; $FF for switches that have none.
    MayMove:
    mov bl, [EgaSwitches]
    and bx, SWITCH_BITS
    cs
    mov bl, [bx+SwitchesForOtherPorts-VGA_BASE]
    mov bh, bl
    mov dx, [CrtcPort]
    cmp al, 7
    je ForMonochrome
    cmp al, $0F
    je ForMonochrome

    ; A color mode. If the ports are the monochrome ones and <Equipment> has a color display now, go to the color ports.
    cmp dx, ColorCrtc
    je HavePorts
    mov ah, [Equipment]
    and ah, DISPLAY_BITS
    cmp ah, DISPLAY_MONOCHROME
    je StillMonochrome
    and byte [EgaState], <~MONOCHROME_PORTS
    mov dx, ColorCrtc
    cmp bl, $FF
    nop
    je HavePorts

    ; The table has the switches for 200 lines in color. For more, one is added.
    mov bh, [VgaState]
    shl bh, 1
    cmc
    adc bl, 0
    and byte [VgaState], <~LINES_200
    jmps StoreSwitches
    StillMonochrome:
    mov al, 7                           ; a color mode with a monochrome display becomes mode 7
    jmps HavePorts

    ; A monochrome mode. If the ports are the color ones and <Equipment> has the monochrome display now, go to the
    ; monochrome ports. <LINES_200> remembers that the color modes had 200 lines.
    ForMonochrome:
    cmp dx, MonochromeCrtc
    je HavePorts
    mov ah, [Equipment]
    and ah, DISPLAY_BITS
    cmp ah, DISPLAY_MONOCHROME
    jne StillColor
    or byte [EgaState], MONOCHROME_PORTS
    mov dx, MonochromeCrtc
    cmp bl, $FF
    nop
    je HavePorts
    and bh, LINES_200
    and byte [VgaState], <~LINES_200
    or [VgaState], bh

    ; The table's higher bits go into the feature connector's inputs too, where they have no meaning.
    StoreSwitches:
    and byte [EgaSwitches], <~SWITCH_BITS
    or [EgaSwitches], bl
    jmps HavePorts
    StillColor:
    mov al, 0                           ; a monochrome mode with a color display becomes mode 0

    ; Interrupt $43 is the ROM's characters of 8 lines, until a graphics mode has others.
    HavePorts:
    cli
    mov word [FontVector], SmallFont-VGA_BASE
    mov [FontVector+2], cs
    sti
    and byte [EgaState], <~(OTHER_ADAPTER|WAIT_FOR_RETRACE)
    mov [DisplayMode], al

    ; Which adapter does the first display belong to?
    mov ah, [Equipment]
    and ah, DISPLAY_BITS
    cmp ah, DISPLAY_MONOCHROME
    jne InColor
    test byte [EgaState], MONOCHROME_PORTS
    je ForMda

    ; The VGA's, at the monochrome ports: modes 7 and 15 are the only ones.
    mov dx, MonochromeCrtc
    cmp al, $0F
    je OnVga
    cmp al, 7
    je OnVga
    mov byte [DisplayMode], 7
    and byte [EgaState], <~MEMORY_KEPT
    jmps OnVga

    ; The other adapter's, an MDA with 25 rows of 14 lines.
    ForMda:
    mov byte [LastRow], 24
    mov word [CharacterHeight], 14
    mov al, [DisplayMode]
    mov ah, 0
    int $42
    mov word [CursorShape], $0B0C       ; lines 11 and 12
    or byte [EgaState], OTHER_ADAPTER
    jmp ReturnFromDisplay

    ; The other adapter's, a CGA with 25 rows of 8 lines. In modes 2 and 3 it shows snow when its memory is used at the
    ; wrong time.
    ForCga:
    mov byte [LastRow], 24
    mov word [CharacterHeight], 8
    mov al, [DisplayMode]
    mov ah, 0
    or byte [EgaState], OTHER_ADAPTER
    cmp al, 1
    jbe OtherSetsMode
    cmp al, 4
    jae OtherSetsMode
    or byte [EgaState], WAIT_FOR_RETRACE
    OtherSetsMode:
    int $42
    jmp ReturnFromDisplay
    InColor:
    test byte [EgaState], MONOCHROME_PORTS
    jne ForCga

    ; The VGA's, at the color ports: any mode but 7 and 15.
    mov dx, ColorCrtc
    cmp al, $0F
    je NotInColor
    cmp al, 7
    jne OnVga
    NotInColor:
    mov byte [DisplayMode], 0
    and byte [EgaState], <~MEMORY_KEPT
    OnVga:
    mov [CrtcPort], dx

    ; Page 0, and the cursors of all eight pages at the top left.
    mov word [PageStart], 0
    mov byte [DisplayPage], 0
    mov cx, 8
    mov di, CursorPositions
    push ds
    pop es
    sub ax, ax
    rep
    stosw
    mov ah, [DisplayMode]
    call FindTextLines
    call LoadModeTables

    ; The mode's sizes.
    call FindModeValues
    es
    mov al, [bx]
    sub ah, ah
    mov [Columns], ax
    es
    mov al, [bx+VALUES_LAST_ROW]
    mov [LastRow], al
    es
    mov al, [bx+VALUES_HEIGHT]
    mov [CharacterHeight], ax
    es
    mov ax, [bx+VALUES_PAGE_LENGTH]
    mov [PageLength], ax

    ; The cursor's lines are in the CRT controller's registers 10 and 11.
    es
    mov ax, [bx+VALUES_CRTC+CRTC_CURSOR_START]
    xchg al, ah
    mov [CursorShape], ax
    mov di, [CrtcPort]
    call WriteValues
    xor al, al                          ; the feature connector's outputs are 0
    out dx, al

    ; Color page 0. This turns the picture off, and the sequencer hides it while the palette, the colors and the memory
    ; change.
    cli
    in al, dx
    mov dx, AttributeController
    mov al, COLOR_PAGE
    out dx, al
    xor al, al
    out dx, al
    sti
    mov ah, HIDE_PICTURE
    call SetPicture
    push ax

    ; The palette, the border and the colors.
    test byte [VgaState], KEEP_COLORS
    jne PaletteKept
    mov cx, 22
    xor di, di
    mov bp, 1
    push bx
    add bx, 35                          ; <VALUES_ATTRIBUTES>
    call LoadStatusPort
    call WritePalette
    pop bx
    call CopyPalette
    mov ah, [DisplayMode]
    call FindTextLines
    mov bl, al                          ; the lines
    mov al, [VgaState]
    and al, GRAY_COLORS|MONOCHROME_MONITOR
    shr al, 1
    call LoadModeColors
    PaletteKept:
    call ClearMemory
    pop ax
    call SetPicture                     ; as it was before
    mov ah, [DisplayMode]
    call IsTextMode
    je InText

    ; A graphics mode has no cursor, and its characters are the ROM's or the program's.
    mov word [CursorShape], 0
    call LoadGraphicsFont
    mov bx, $010C
    cli
    mov [bx], ax
    mov [bx+2], cs
    sti

    ; Has the program a font for the mode?
    les bx, [SaveTable]
    es
    les bx, [bx+3*4]
    mov ax, es
    or ax, bx
    je GraphicsSet
    mov si, 7
    mov ah, [DisplayMode]
    call FindModeInList
    jb GraphicsSet

    ; It has: the rows, the height and the address.
    es
    mov al, [bx]
    dec al
    mov [LastRow], al
    es
    mov ax, [bx+1]
    mov [CharacterHeight], ax
    cli
    es
    mov ax, [bx+3]
    mov [FontVector], ax
    es
    mov ax, [bx+5]
    mov [FontVector+2], ax
    sti
    GraphicsSet:
    jmp FindColors

    ; A text mode: the ROM's characters go to block 0.
    InText:
    mov cx, [CrtcPort]
    call OpenFonts
    mov ah, [DisplayMode]
    call FindTextLines
    mov bl, 0
    call FindTextFont
    mov ax, PLANES_SEGMENT
    call LoadCharacters
    cs
    mov ds, [ZeroSegment-VGA_BASE]

    ; Has the program a font for the mode?
    les bx, [SaveTable]
    es
    les bx, [bx+2*4]
    mov ax, es
    or ax, bx
    je SecondFont
    mov si, $000B                       ; the modes that it is for start at byte 11
    mov ah, [DisplayMode]
    call FindModeInList
    jb SecondFont

    ; The table is as function $11 needs the font, but BX has the height and the block the other way round in memory.
    es
    mov ah, [bx]
    es
    mov al, [bx+1]
    es
    mov cx, [bx+2]
    es
    mov dx, [bx+4]
    es
    mov bp, [bx+6]
    es
    mov ds, [bx+8]
    push es
    push bx
    mov bx, ax
    mov ax, PLANES_SEGMENT
    call LoadCharacters
    call FitCharacters
    pop bx
    pop es

    ; The rows, or $FF for as many as fit, which <FitCharacters> has set.
    es
    mov al, [bx+10]
    cmp al, $FF
    je SecondFont
    dec al
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    mov [LastRow], al

    ; Has the program a second font, with characters as high as the first one's?
    SecondFont:
    les bx, [SaveTable]
    es
    les bx, [bx+4*4]
    mov ax, es
    or ax, bx
    je FontsLoaded
    es
    les bx, [bx+2+4]
    mov ax, es
    or ax, bx
    je FontsLoaded
    mov si, 7                           ; the modes that it is for start at byte 7
    mov ah, [DisplayMode]
    call FindModeInList
    jb FontsLoaded
    mov ah, [CharacterHeight]
    es
    cmp ah, [bx]
    jne FontsLoaded

    ; It has 256 characters, which go to a block of their own, and the attribute's bit 3 chooses them.
    es
    mov ah, [bx]
    es
    mov al, [bx+1]
    mov cx, $0100
    mov dx, 0
    es
    mov bp, [bx+3]
    es
    mov ds, [bx+3+2]
    push es
    push bx
    mov bx, ax
    and bl, $7F
    mov ax, PLANES_SEGMENT
    call LoadCharacters
    pop bx
    pop es
    mov al, CHARACTER_BLOCKS
    mov dx, Sequencer
    out dx, al
    inc dx
    in al, dx
    dec dx
    and al, $13
    mov cl, al
    es
    mov al, [bx+1]
    shl al, 1
    shl al, 1
    mov ah, al
    shl ah, 1
    and al, $0C
    and ah, $20
    or ah, al
    or ah, cl
    mov al, CHARACTER_BLOCKS
    out dx, ax
    FontsLoaded:
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    mov cx, [CrtcPort]
    call CloseFonts

    ; Has the program a palette and colors for the mode?
    FindColors:
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    les bx, [SaveTable]
    es
    les bx, [bx+4*4]
    mov ax, es
    or ax, bx
    jne HaveSecondTable
    jmps Finish
    nop
    HaveSecondTable:
    es
    les bx, [bx+2+2*4]
    mov ax, es
    or ax, bx
    je Finish
    mov si, 20
    mov ah, [DisplayMode]
    call FindModeInList
    jb Finish

    ; It has: the palette.
    es
    mov cx, [bx+4]
    jcxz NoPalette
    push es
    push bx
    es
    mov di, [bx+6]
    es
    les bx, [bx+8]
    xor bp, bp
    call LoadStatusPort
    test byte [VgaState], KEEP_COLORS
    jne PaletteDone
    call WritePalette
    PaletteDone:
    pop bx
    pop es

    ; The colors, gray when they should be.
    NoPalette:
    es
    mov cx, [bx+12]
    jcxz NoColors
    push es
    push bx
    es
    mov di, [bx+14]
    es
    les bx, [bx+16]
    mov dl, [VgaState]
    and dl, GRAY_COLORS|MONOCHROME_MONITOR
    shr dl, 1
    test byte [VgaState], KEEP_COLORS
    jne ColorsDone
    call WriteColors
    ColorsDone:
    pop bx
    pop es

    ; The underline: 0 leaves it as it is, 1 puts it on a character's last line, and $FF has none.
    NoColors:
    es
    mov al, [bx]
    or al, al
    je Finish
    js NoUnderline
    mov ah, [CharacterHeight]
    dec ah
    jmps HaveLine
    NoUnderline:
    mov ah, 31
    HaveLine:
    mov al, CRTC_UNDERLINE
    mov dx, [CrtcPort]
    out dx, ax

    ; The picture, and what a CGA's or an MDA's registers would have.
    Finish:
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    call ShowPicture
    cmp byte [DisplayMode], 7
    ja Done
    mov bx, ModeRegisters-VGA_BASE
    mov al, [DisplayMode]
    sub ah, ah
    add bx, ax
    cs
    mov al, [bx]
    mov [ModeRegister], al
    mov al, $30
    cmp byte [DisplayMode], 6
    jne HaveColors
    mov al, $3F
    HaveColors:
    mov [ColorRegister], al
    Done:
    jmp ReturnFromDisplay
.endproc

;; What a CGA's or an MDA's mode register would have for modes 0 to 7.
ModeRegisters:
    .byte $2C, $28, $2D, $29, $2A, $2E, $1E, $29

;; What the switches become when the VGA goes to its other ports, by what they are: $FF for those that the BIOS doesn't
;; use. From the color ports, 6 to 9, it is 11, with bit 7 set for those with 200 lines. From the monochrome ones it is
;; 8, for 200 lines, with bit 6 set, which nothing uses.
SwitchesForOtherPorts:
    .byte $FF, $FF, $FF, $FF, $FF, $FF, $8B, $8B
    .byte $8B, $0B, $48, $48, $FF, $FF, $FF, $FF
