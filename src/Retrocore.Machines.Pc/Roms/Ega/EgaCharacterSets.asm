; retrocore: style=strict

;; The characters' shapes: loading them for the text modes, and choosing them for the graphics modes.

;; Loads shapes for the text modes into plane 2. The EGA goes into <LOADING_MODES> for it, which changes its registers:
;; the mode's own must be written afterwards.
;; In: AL = 0 for shapes that <LoadCharacters> takes, 1 for the ROM's of 14 lines, 2 for those of 8; BL = the block, 0
;;     to 3; and for AL = 0, the rest that <LoadCharacters> takes
;; Also: CH_GEN (EGATR84)
.proc LoadCharacterSet
    push ax
    push bp
    push bx
    push cx
    push dx
    push es
    call SetDataSegment
    mov al, [DisplayMode]
    push ax
    cmp al, 7
    je Monochrome
    mov byte [DisplayMode], LOADING_MODES
    jmps SetMode
    Monochrome:
    mov byte [DisplayMode], LOADING_MODES+1
    SetMode:
    call SetRegisters
    call SetDataSegment
    pop ax
    mov [DisplayMode], al
    pop es
    pop dx
    pop cx
    pop bx
    pop bp
    pop ax
    or al, al
    je LoadCharacters

    ; All 256 of the ROM's.
    push cs
    pop es
    sub dx, dx
    mov cx, $0100
    dec al
    jne EightLines
    mov bh, 14
    mov bp, TallFont-EGA_BASE
    jmps LoadCharacters
    EightLines:
    mov bh, 8
    mov bp, SmallFont-EGA_BASE
    ; Falls into <LoadCharacters>.
.endproc

;; Copies characters' shapes to plane 2, where each has 32 bytes and a block of 256 starts every 16K. The EGA must be in
;; one of <LOADING_MODES>.
;; In: ES:BP = the shapes, BH = the bytes of one, BL = the block, CX = how many, DX = the first character
;; Out: BL = 0, CX = 0, DS = the caller's ES, ES = <PLANES_SEGMENT>
;; Keeps: BH, BP
;; Also: DO_MAP2 (EGATR84)
.proc LoadCharacters
    push es
    pop ds
    push dx
    mov dx, PLANES_SEGMENT
    mov es, dx
    pop dx

    ; DX = the first one's place.
    push cx
    mov cl, 5
    shl dx, cl
    pop cx
    or bl, bl
    je HaveBlock
    NextBlock:
    add dx, $4000
    dec bl
    jne NextBlock
    HaveBlock:
    mov al, bh
    sub ah, ah
    mov di, dx
    mov si, bp
    jcxz Done
    NextCharacter:
    push cx
    mov cx, ax
    rep
    movsb
    sub di, ax
    add di, 32
    pop cx
    loop NextCharacter
    Done:
    ret
.endproc

;; Makes the text rows as high as a new set's characters, for <SetCharacters>, and works out what follows from that.
;; In: AX = the characters' lines
;; Also: BRK_1 (EGATR84)
.proc SetCharacterHeight
    call SetDataSegment
    mov [CharacterHeight], ax
    mov dx, [CrtcPort]
    cmp byte [DisplayMode], 7
    jne NotMonochrome

    ; Mode 7's underline goes to the line after the character's last, so there is none. The mode's own value is the last
    ; line.
    mov ah, CRTC_UNDERLINE
    call OutIndexed
    NotMonochrome:
    dec al
    mov ah, CRTC_LAST_LINE
    call OutIndexed

    ; The cursor is to get the last two lines. But <SetCursorShape> takes them for a CGA's, and with an Enhanced Color
    ; Display in modes 0 to 3 it moves them down, so there is no cursor when a character has more than 6 lines.
    dec al
    mov ch, al
    mov cl, al
    inc cl
    mov ah, 1
    int $10

    ; AX = the picture's lines, 350 for any mode above 3.
    mov bl, [DisplayMode]
    mov ax, 350
    cmp bl, 3
    ja HaveLines
    call IsEnhanced
    jb HaveLines
    mov ax, 200
    HaveLines:
    cwd
    div word [CharacterHeight]
    dec ax
    mov [LastRow], al
    inc al
    sub ah, ah

    ; The picture ends with the last full row.
    mul word [CharacterHeight]
    dec ax
    mov dx, [CrtcPort]
    mov ah, CRTC_LAST_SCAN_LINE
    call OutIndexed

    ; A page has the rows and 256 bytes more.
    mov al, [LastRow]
    inc al
    mul byte [Columns]
    shl ax, 1
    add ax, $0100
    mov [PageLength], ax
    call ShowPictureAgain
    jmp ReturnFromDisplay
.endproc

;; Interrupt $10, AH = $11: sets the characters' shapes.
;; In: AL = 0, 1 or 2 to load a set for text, as <LoadCharacterSet> takes it; 3 to choose the blocks that text uses: BL
;;     = <CHARACTER_BLOCKS>; $10, $11 or $12 to load one as 0, 1 and 2 do, and make the rows fit it; $20 to choose the
;;     upper 128 shapes of modes 4 to 6: ES:BP = where they are; $21 to choose the shapes for graphics: ES:BP = where,
;;     CX = the bytes of one; $22 or $23 to choose the ROM's of 14 lines, or 8; $30 to read about them: BH = what. For
;;     $21 to $23, BL = the rows: 1 for 14, 2 for 25, 3 for 43, or 0 for the number in DL
;; Out: for AL = $30, CX = the characters' lines, DL = the number of the last row, ES:BP = the address: with BH = 0 of
;;     the upper shapes of modes 4 to 6, 1 of the shapes for graphics, and in the ROM with 2 of those of 14 lines, 3 of
;;     those of 8, 4 of the upper half of those, 5 of the ones for 9 dots
;; Also: AH11 (EGATR84)
.proc SetCharacters
    cmp al, $10
    jae LoadAndFit
    cmp al, 3
    jae NotLoad

    ; AL = 0 to 2. The mode's values come back. The cursor gets the mode's own lines, not those that the program had
    ; set.
    call LoadCharacterSet
    call SetRegisters
    call ShowPictureAgain
    call SetDataSegment
    mov cx, [CursorShape]
    mov ah, 1
    int $10
    jmp ReturnFromDisplay
    NotLoad:
    jne Done

    ; AL = 3, with the sequencer held still.
    mov dh, EGA_PORTS
    mov dl, <Sequencer
    mov ax, SEQUENCER_RESET*256+1
    call OutIndexed
    mov ah, CHARACTER_BLOCKS
    mov al, bl
    call OutIndexed
    mov ax, SEQUENCER_RESET*256+3
    call OutIndexed
    Done:
    jmp ReturnFromDisplay
.endproc

;; Loads a set and makes the rows fit it, for <SetCharacters> with AL = $10 to $12.
;; In: AL = the function's number, and what <LoadCharacterSet> takes
;; Also: AH11_ALPHA1 (EGATR84)
.proc LoadAndFit
    cmp al, $20
    jae ChooseGraphicsSet
    sub al, $10
    cmp al, 2
    ja SetCharacters::Done
    push ax
    push bx
    call LoadCharacterSet
    call SetRegisters
    pop bx
    pop ax

    ; AL = the characters' lines: the program's own, 14 or 8.
    mov ah, al
    or ah, ah
    mov al, bh
    je HaveHeight
    mov al, 8
    cmp ah, 1
    jne HaveHeight
    mov al, $0E
    HaveHeight:
    sub ah, ah
    jmp SetCharacterHeight
.endproc

;; Chooses the shapes for the graphics modes, for <SetCharacters> with AL = $20 to $23.
;; In: AL = the function's number, and what it takes
;; Also: AH11_GRAPHICS (EGATR84)
.proc ChooseGraphicsSet
    cmp al, $30
    jae ReadAboutSets
    sub al, $20
    jne NotUpper

    ; AL = $20.
    sub dx, dx
    mov ds, dx
    cli
    mov [UpperFontVector], bp
    mov [UpperFontVector+2], es
    sti
    Done:
    jmp ReturnFromDisplay
    NotUpper:
    push dx
    sub dx, dx
    mov ds, dx
    pop dx
    cmp al, 3
    ja Done
    dec al
    je HaveSet

    ; The ROM's.
    push cs
    pop es
    dec al
    jne EightLines
    mov cx, 14
    mov bp, TallFont-EGA_BASE
    jmps HaveSet
    EightLines:
    mov cx, 8
    mov bp, SmallFont-EGA_BASE
    HaveSet:
    cli
    mov [FontVector], bp
    mov [FontVector+2], es
    sti
    call SetDataSegment
    mov [CharacterHeight], cx
    mov al, bl

    ; The rows, by BL, or DL when that is 0.
    mov bx, RowCounts-EGA_BASE
    or al, al
    jne ByNumber
    mov al, dl
    jmps HaveRows
    nop
    ByNumber:
    cmp al, 3
    jbe HaveNumber
    mov al, 2                           ; 25 for a number that isn't one of them
    HaveNumber:
    cs
    xlat
    HaveRows:
    dec al
    mov [LastRow], al
    jmp ReturnFromDisplay
.endproc

;; The rows of text on a graphics screen, by the number in BL. The first isn't used.
;; Also: RT (EGATR84)
RowCounts:
    .byte 0, 14, 25, 43

;; Tells about the characters' shapes, for <SetCharacters> with AL = $30.
;; In: AL = the function's number, BH = what to tell
;; Out: CX = the characters' lines, DL = the number of the last row, ES:BP = the address
;; Also: AH11_INFORM (EGATR84)
.proc ReadAboutSets
    cmp al, $30
    je Tell
    Done:
    jmp ReturnFromDisplay
    Tell:
    mov cx, [CharacterHeight]
    mov dl, [LastRow]
    cmp bh, 7                           ; there are only four in the table, up to 5
    ja Done
    cmp bh, 1
    ja InRom
    push dx
    sub dx, dx
    mov ds, dx
    pop dx
    or bh, bh
    jne GraphicsSet
    les bp, [UpperFontVector]
    jmps Return
    nop
    GraphicsSet:
    les bp, [FontVector]
    jmps Return
    nop

    ; 6 and 7 pass, but get a word of the code after <RomSets> as the address.
    InRom:
    sub bh, 2
    mov bl, bh
    sub bh, bh
    shl bx, 1
    add bx, RomSets-EGA_BASE
    cs
    mov bp, [bx]
    push cs
    pop es

    ; BP, CX, DX and ES go back as they are now.
    Return:
    pop di
    pop si
    pop bx
    pop ax
    pop ax
    pop ds
    pop ax
    pop ax
    iret
.endproc

;; The ROM's shapes, for <ReadAboutSets>.
;; Also: TBL_5 (EGATR84)
RomSets:
    .word TallFont-EGA_BASE
    .word SmallFont-EGA_BASE
    .word UpperFont-EGA_BASE
    .word WideCharacters-EGA_BASE
