; retrocore: style=strict

;; Interrupt $10's AH = $1A, $1B and $1C: which displays there are, what the VGA does and has, and saving all of that.

;; Interrupt $10, AH = $1A: tells which two displays the machine has, or changes that.
;; In: AL = 0 to read it, 1 to change it: BL = the display in use, BH = the other one
;; Out: AL = $1A, or as it was when it isn't 0 or 1; for AL = 0, BL = the display in use, BH = the other one:
;;     <NO_DISPLAY>, <MDA_DISPLAY> and so on, or $FF for both when <DisplayCombination> is $FF
.proc ReadCombination
    cmp al, 0
    je Read
    cmp al, 1
    je Change
    jmps ReturnFromDisplay
    Read:
    mov al, [DisplayCombination]
    call LoadCombination
    call PutActiveFirst

    ; BX goes back as it is now.
    pop di
    pop si
    pop cx
    pop cx
    pop dx
    pop ds
    pop es
    pop bp
    mov al, $1A
    iret
    Change:
    call FindCombinationNumber
    mov [DisplayCombination], al
    mov al, $1A
    ReturnFromDisplay:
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

;; Looks for two displays in the table of combinations, in either order.
;; In: BL and BH = the displays, DS = 0
;; Out: AL = their place in it, or $FF
;; Keeps: DI, BP, DS
.proc FindCombinationNumber
    mov dx, bx
    xchg bh, bl
    mov ax, bx
    call LoadCombinations
    mov bx, 0
    es
    mov cl, [si]
    xor ch, ch
    add si, 4
    Next:
    es
    cmp ax, [bx+si]
    je Found
    es
    cmp dx, [bx+si]
    je Found
    add bx, 2
    loop Next
    mov al, $FF
    ret
    Found:
    shr bl, 1
    mov al, bl
    ret
.endproc

;; Finds the table of combinations, the first that <SecondSaveTable> has.
;; In: DS = 0
;; Out: ES:SI = the table
;; Keeps: AX, BX, CX, DX, DI, BP, DS
.proc LoadCombinations
    les si, [SaveTable]
    es
    les si, [si+$0010]
    es
    les si, [si+$0002]
    ret
.endproc

;; Reads two displays from the table of combinations.
;; In: AL = their place in it, DS = 0
;; Out: BX = $FFFF when the table doesn't have it; or BL = a display, BH = another one or <NO_DISPLAY>
;; Keeps: CX, DX, DI, BP, DS
.proc LoadCombination
    call LoadCombinations
    es
    cmp al, [si]
    jb InTable
    mov bx, $FFFF
    ret
    InTable:
    add si, 4
    xor ah, ah
    shl ax, 1
    add si, ax
    es
    mov bx, [si]
    cmp bl, 0
    jne Done
    xchg bl, bh
    Done:
    ret
.endproc

;; Puts the display in use first, by whether it is a monochrome one: their numbers are odd.
;; In: BL and BH = the displays, DS = 0
;; Out: BL = the one in use, BH = the other one
;; Keeps: AH, CX, DX, SI, DI, BP, DS, ES
.proc PutActiveFirst
    cmp bh, 0
    je Done
    mov al, [Equipment]
    and al, DISPLAY_BITS
    cmp al, DISPLAY_MONOCHROME
    je InMonochrome
    test bl, 1
    jne Swap
    jmps Done
    InMonochrome:
    test bl, 1
    jne Done
    Swap:
    xchg bl, bh
    Done:
    ret
.endproc

;; The two displays that a machine can have together: how many pairs, the table's version, the highest number of a
;; display, a byte that isn't used, and the pairs. The first of a pair is 0 when there is only one.
DisplayCombinations:
    .byte 16, 1, 8, 0
    .byte NO_DISPLAY, NO_DISPLAY
    .byte NO_DISPLAY, MDA_DISPLAY
    .byte NO_DISPLAY, CGA_DISPLAY
    .byte CGA_DISPLAY, MDA_DISPLAY
    .byte NO_DISPLAY, EGA_COLOR_DISPLAY
    .byte EGA_COLOR_DISPLAY, MDA_DISPLAY
    .byte NO_DISPLAY, EGA_MONOCHROME_DISPLAY
    .byte CGA_DISPLAY, EGA_MONOCHROME_DISPLAY
    .byte NO_DISPLAY, PROFESSIONAL_DISPLAY
    .byte MDA_DISPLAY, PROFESSIONAL_DISPLAY
    .byte EGA_MONOCHROME_DISPLAY, PROFESSIONAL_DISPLAY
    .byte NO_DISPLAY, VGA_COLOR_DISPLAY
    .byte MDA_DISPLAY, VGA_COLOR_DISPLAY
    .byte NO_DISPLAY, VGA_MONOCHROME_DISPLAY
    .byte CGA_DISPLAY, VGA_MONOCHROME_DISPLAY
    .byte PROFESSIONAL_DISPLAY, VGA_MONOCHROME_DISPLAY

;; Ends <ReadState> when BX isn't 0.
;; Out: AL = 0
.proc RefuseState
    xor al, al
    jmp ReturnFromDisplay
.endproc

;; Interrupt $10, AH = $1B: tells what the VGA does and what it can do.
;;
;; The 64 bytes: the address of <Abilities>; the mode, the columns, the page's length and start, the eight cursors, the
;; cursor's shape, the page shown, the CRT controller's port, <ModeRegister> and <ColorRegister>; the rows, the
;; characters' height; the two displays, as <LoadCombination> gives them; the mode's colors and pages; its lines, as
;; <FindTextLines> gives them; the blocks of the characters whose attribute's bit 3 is 0, and 1; bits; three bytes that
;; are 0; the memory; which tables the program has given; and 13 bytes that are 0.
;;
;; The bits: 0, all modes on all monitors, but it is <ONLY_ADAPTER>; 1, gray colors; 2, a monochrome monitor; 3, a mode
;; leaves the colors as they are; 4, the cursor's lines are changed; 5, blinking.
;; In: BX = 0, ES:DI = where the 64 bytes go
;; Out: AL = $1B, or 0 when BX isn't 0
.proc ReadState
    or bx, bx
    jne RefuseState
    es
    mov word [di], Abilities-VGA_BASE
    inc di
    inc di
    es
    mov [di], cs
    inc di
    inc di
    mov si, DisplayMode
    mov cx, 30                          ; up to <ColorRegister>
    rep
    movsb
    mov si, LastRow
    mov al, [si]
    inc al
    es
    mov [di], al
    inc si
    inc di
    mov cx, 2
    rep
    movsb

    ; The displays.
    mov al, [DisplayCombination]
    push es
    call LoadCombination
    pop es
    es
    mov [di], bl
    inc di
    es
    mov [di], bh

    ; The mode's colors, a word, and its pages.
    mov al, [DisplayMode]
    xor ah, ah
    mov si, ax
    shl si, 1
    add si, ModeColors-VGA_BASE
    cs
    mov bx, [si]
    inc di
    es
    mov [di], bx
    inc di
    lea si, [ModePages-VGA_BASE]
    add si, ax
    cs
    mov bl, [si]
    inc di
    es
    mov [di], bl
    xchg al, ah
    call FindTextLines
    inc di
    es
    mov [di], al

    ; The two blocks of characters: each has its number's bit 2 apart from the other two.
    mov dx, Sequencer
    mov al, CHARACTER_BLOCKS
    out dx, al
    inc dx
    in al, dx
    mov ah, al
    push ax
    and ah, $10
    shr ah, 1
    shr ah, 1
    and al, 3
    or al, ah
    inc di
    es
    mov [di], al
    pop ax
    and ah, $20
    shr ah, 1
    shr ah, 1
    shr ah, 1
    and al, $0C
    shr al, 1
    shr al, 1
    or al, ah
    inc di
    es
    mov [di], al

    ; Blinking.
    mov al, ATTRIBUTE_MODE
    call LoadStatusPort
    call ReadAttributeRegister
    call ShowPicture
    and ah, 8
    shl ah, 1
    shl ah, 1

    ; The cursor's bit is the other way round here.
    mov al, [EgaState]
    and al, PLAIN_CURSOR
    xor al, 1
    mov cl, 4
    shl al, cl
    or al, ah
    mov ah, [VgaState]
    and ah, KEEP_COLORS|MONOCHROME_MONITOR|GRAY_COLORS|ONLY_ADAPTER
    or al, ah
    inc di
    es
    mov [di], al

    ; Three zeros.
    xor al, al
    inc di
    es
    mov [di], al
    inc di
    es
    mov [di], al
    inc di
    es
    mov [di], al

    ; The memory, 3 for 256K.
    mov al, [EgaState]
    and al, MEMORY_BITS
    mov cl, 5
    shr al, cl
    inc di
    es
    mov [di], al

    ; Which tables the program has given: bit 0, a second font for text; 1, a copy of the palette; 2, a font for text;
    ; 3, one for graphics; 4, a palette and colors; 5, its own combinations of displays.
    push es
    xor cl, cl
    les bx, [SaveTable]
    push es
    es
    les si, [bx+4]
    mov ax, es
    or ax, si
    je NoCopy
    or cl, 2
    NoCopy:
    pop es
    push es
    es
    les si, [bx+8]
    mov ax, es
    or ax, si
    je NoTextFont
    or cl, 4
    NoTextFont:
    pop es
    push es
    es
    les si, [bx+12]
    mov ax, es
    or ax, si
    je NoGraphicsFont
    or cl, 8
    NoGraphicsFont:
    pop es
    es
    les si, [bx+16]
    mov ax, es
    or ax, si
    je HaveTables
    push es
    mov bx, si
    es
    les si, [bx+6]
    mov ax, es
    or ax, si
    je NoSecondFont
    or cl, 1
    NoSecondFont:
    pop es
    push es
    es
    les si, [bx+10]
    mov ax, es
    or ax, si
    je NoPalette
    or cl, $10
    NoPalette:
    pop es
    es
    les si, [bx+2]
    mov ax, es
    mov bx, cs
    cmp ax, bx
    je HaveTables
    or cl, $20
    HaveTables:
    pop es
    inc di
    es
    mov [di], cl
    inc di
    mov cx, 13
    xor al, al
    rep
    stosb
    mov al, $1B
    jmp ReturnFromDisplay
.endproc

;; How many colors the modes from 0 to $13 have, for <ReadState>: 0 for a monochrome monitor's, for mode 8, or for no
;; such mode.
ModeColors:
    .word 16, 16, 16, 16, 4, 4, 2, 0
    .word 0, 0, 0, 0, 0, 16, 16, 0
    .word 16, 2, 16, 256

;; How many pages the modes from 0 to $13 have, for <ReadState>.
ModePages:
    .byte 8, 8, 8, 8, 1, 1, 1, 8
    .byte 0, 0, 0, 0, 0, 8, 4, 2
    .byte 2, 1, 1, 1

;; What the VGA can do, for <ReadState>: a bit for each mode from 0 to $13, in three bytes; four bytes that are 0; bits
;; for 200, 350 and 400 lines; the blocks of characters that text can use at once, and all of them; two bytes of bits
;; for the services; two that are 0; a byte of bits for the tables that <SaveTable> can have; and a last 0.
;;
;; The services: bit 0, all modes on all monitors; 1, gray colors; 2, the characters' shapes; 3, setting the colors with
;; a mode; 4, changing the cursor's lines; 5, 64 colors in the palette; 6, 256 colors; 7, choosing 16 of the 256. In the
;; second byte, bit 0 would be the light pen, 1 is saving the state, 2 blinking, and 3 the combinations of displays.
Abilities:
    .byte %11111111, %11100000, %00001111
    .byte 0, 0, 0, 0
    .byte %00000111
    .byte 2, 8
    .byte %11111111, %00001110
    .byte 0, 0
    .byte %00111111
    .byte 0

;; Interrupt $10, AH = $1C: saves what the VGA does, or puts it back.
;; In: AL = 0 to tell how much memory that takes, 1 to save, 2 to put back; CX = a bit for each part: 0, the registers;
;;     1, the variables; 2, the converters' colors; ES:BX = the memory
;; Out: AL = $1C, or 0 when there is nothing to do, or for AL = 1 and 2 without the colors; for AL = 0, BX = the memory
;;     in units of 64 bytes
.proc SaveState
    cmp al, 0
    jne NotSize
    jmps FindStateSize
    NotSize:
    cmp al, 1
    jne NotSave
    jmps SaveParts
    NotSave:
    cmp al, 2
    jne RefuseSave
    jmp RestoreParts
.endproc

;; Ends <SaveState>.
;; Out: AL = $1C
.proc EndState
    mov al, $1C
    jmp ReturnFromDisplay
.endproc

;; <SaveState> with AL = 0: tells how much memory it takes.
;; In: CX = the parts
;; Out: AL = $1C, BX = the memory in units of 64 bytes; or AL = 0 without any part
.proc FindStateSize
    mov ax, STATE_HEADER
    xor dx, dx
    test cx, 7
    je RefuseSave
    test cx, 1
    je NoRegisters
    add ax, STATE_REGISTERS
    adc dx, 0
    NoRegisters:
    test cx, 2
    je NoVariables
    add ax, STATE_VARIABLES
    adc dx, 0
    NoVariables:
    test cx, 4
    je NoColors
    add ax, STATE_COLORS
    adc dx, 0
    NoColors:
    mov bx, 64
    div bx
    cmp dx, 0
    je Rounded
    inc ax
    Rounded:
    mov bx, ax

    ; BX goes back as it is now.
    pop di
    pop si
    pop ax
    mov al, $1C
    pop cx
    pop dx
    pop ds
    pop es
    pop bp
    iret
.endproc

;; Ends <SaveState> with nothing done.
;; Out: AL = 0
.proc RefuseSave
    mov al, 0
    jmp ReturnFromDisplay
.endproc

;; <SaveState> with AL = 1: saves the parts one after the other. The memory starts with <STATE_HEADER> bytes, which have
;; the offset of each part.
;; In: CX = the parts, ES:BX = the memory
;; Out: AL = $1C, or 0 when the colors aren't one of the parts
.proc SaveParts
    mov dx, bx                          ; each part's place
    add dx, 32                          ; <STATE_HEADER>
    test cx, 1
    je NoRegisters
    push cx
    push bx
    es
    mov [bx], dx
    mov bx, dx
    add dx, 70                          ; <STATE_REGISTERS>
    push dx
    mov di, [CrtcPort]
    push ds
    cs
    mov ds, [PlanesSegmentWord-VGA_BASE]
    call SaveRegisters
    pop ds
    pop dx
    pop bx
    pop cx
    NoRegisters:
    test cx, 2
    je NoVariables
    push cx
    push bx
    es
    mov [bx+2], dx
    mov bx, dx
    add dx, 58                          ; <STATE_VARIABLES>
    push dx
    call SaveVariables
    pop dx
    pop bx
    pop cx

    ; Without the colors, the parts are saved but AL says that nothing was done.
    NoVariables:
    test cx, 4
    je RefuseSave
    es
    mov [bx+4], dx
    mov bx, dx
    mov di, [CrtcPort]
    call SaveColors

    ; <SaveColorState> turned the picture off.
    call ShowPicture
    jmp EndState
.endproc

;; <SaveState> with AL = 2: puts the parts back.
;; In: CX = the parts, ES:BX = the memory
;; Out: AL = $1C, or 0 when the colors aren't one of the parts
.proc RestoreParts
    test cx, 1
    je NoRegisters
    push cx
    push bx
    es
    mov bx, [bx]
    push ds
    cs
    mov ds, [PlanesSegmentWord-VGA_BASE]
    call RestoreRegisters
    pop ds
    pop bx
    pop cx
    NoRegisters:
    test cx, 2
    je NoVariables
    push cx
    push bx
    es
    mov bx, [bx+2]
    call RestoreVariables
    pop bx
    pop cx
    NoVariables:
    test cx, 4
    je Refuse
    es
    mov bx, [bx+4]

    ; After the variables, DS isn't 0 but the segment of what was saved, so this is a word of the caller's.
    mov di, [CrtcPort]
    call RestoreColors
    jmp EndState
    Refuse:
    jmp RefuseSave
.endproc

;; Saves the display's variables and vectors: the display's bits of <Equipment>; from <DisplayMode> on, 30 bytes; from
;; <LastRow> on, seven; <SaveTable>; and the vectors of interrupts 5, $1D, $1F and $43.
;; In: ES:BX = where they go, DS = 0
;; Out: DI = the byte after them
;; Keeps: BX, DX, BP, DS, ES
.proc SaveVariables
    push es
    mov di, bx
    mov al, [Equipment]
    and al, DISPLAY_BITS
    es
    mov [di], al
    inc di
    lea si, [DisplayMode]
    mov cx, 30
    rep
    movsb
    lea si, [LastRow]
    mov cx, 7
    rep
    movsb
    lea si, [SaveTable]
    cli
    call CopyVector
    lea si, [PrintScreenVector]
    call CopyVector
    lea si, [ModeParameterVector]
    call CopyVector
    lea si, [UpperFontVector]
    call CopyVector
    lea si, [FontVector]
    call CopyVector
    sti
    pop es
    ret
.endproc

;; Puts back what <SaveVariables> saved.
;; In: ES:BX = what was saved, DS = 0
;; Out: DS = the caller's ES
;; Keeps: BX, DX, BP, ES
.proc RestoreVariables
    es
    mov al, [bx]
    and byte [Equipment], <~DISPLAY_BITS
    or [Equipment], al
    push es
    mov ax, ds
    push es
    pop ds
    mov si, bx
    mov es, ax
    inc si
    lea di, [DisplayMode]
    mov cx, 30
    rep
    movsb
    lea di, [LastRow]
    mov cx, 7
    rep
    movsb
    lea di, [SaveTable]
    cli
    call CopyVector
    lea di, [PrintScreenVector]
    call CopyVector
    lea di, [ModeParameterVector]
    call CopyVector
    lea di, [UpperFontVector]
    call CopyVector
    lea di, [FontVector]
    call CopyVector
    sti
    pop es
    ret
.endproc

;; Copies an address.
;; In: DS:SI = where it is, ES:DI = where it goes; the direction flag is 0
;; Out: SI and DI = 4 more, CX = 0
;; Keeps: AX, BX, DX, BP, DS, ES
.proc CopyVector
    mov cx, 4
    rep
    movsb
    ret
.endproc
