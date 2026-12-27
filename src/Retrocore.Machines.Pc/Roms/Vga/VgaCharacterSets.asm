; retrocore: style=strict

;; Interrupt $10's AH = $11: the characters' shapes.

;; Interrupt $10, AH = $11: sets the characters' shapes.
;; In: AL = 0, 1, 2 or 4 to load a set for text: ES:BP = a program's, with BH = the bytes of one, CX = how many and DX =
;;     the first character, or the ROM's of 14, 8 or 16 lines; BL = the block, 0 to 7; 3 to choose the blocks that text
;;     uses: BL = <CHARACTER_BLOCKS>; $10, $11, $12 or $14 to load one as 0, 1, 2 and 4 do, and make the rows fit it;
;;     $20 to choose the upper 128 shapes of modes 4 to 6: ES:BP = where they are; $21 to choose the shapes for
;;     graphics: ES:BP = where, CX = the bytes of one; $22, $23 or $24 to choose the ROM's of 14, 8 or 16 lines; $30 to
;;     read about them: BH = what. For $21 to $24, BL = the rows: 1 for 14, 2 for 25, 3 for 43, or 0 for the number in
;;     DL
;; Out: for AL = $30, CX = the characters' lines, DL = the number of the last row, ES:BP = the address: with BH = 0 of
;;     the upper shapes of modes 4 to 6, 1 of the shapes for graphics, and in the ROM with 2 of those of 14 lines, 3 of
;;     those of 8, 4 of the upper half of those, 5 of the ones of 14 lines for 9 dots, 6 of those of 16 lines, 7 of the
;;     ones of 16 lines for 9 dots
.proc SetCharacters
    cmp al, 0
    jne Not0
    push es
    pop ds
    jmps LoadSet
    Not0:
    cmp al, 1
    jne Not1
    jmps LoadSet
    Not1:
    cmp al, 2
    jne Not2
    jmps LoadSet
    Not2:
    cmp al, 3
    jne Not3
    jmps SetBlocks
    nop
    Not3:
    cmp al, 4
    jne Not4
    dec al                              ; <LoadCharacterSet> has 16 lines as 3
    jmps LoadSet
    Not4:
    cmp al, $10
    jne Not10
    push es
    pop ds
    jmps LoadAndFit
    nop
    Not10:
    cmp al, $11
    jne Not11
    jmps LoadAndFit
    nop
    Not11:
    cmp al, $12
    jne Not12
    jmps LoadAndFit
    nop
    Not12:
    cmp al, $14
    jne Not14
    dec al                              ; <LoadCharacterSet> has 16 lines as 3
    jmps LoadAndFit
    Not14:
    cmp al, $20
    jne Not20
    jmp ChooseUpperShapes
    Not20:
    cmp al, $21
    jne Not21
    jmp ChooseGraphicsSet
    Not21:
    cmp al, $22
    jne Not22
    jmp ChooseGraphicsSet
    Not22:
    cmp al, $23
    jne Not23
    jmp ChooseGraphicsSet
    Not23:
    cmp al, $24
    jne Not24
    jmp ChooseGraphicsSet
    Not24:
    cmp al, $30
    jne Done
    jmp ReadAboutSets
    Done:
    jmp ReturnFromDisplay
.endproc

;; <SetCharacters> with AL = 0, 1, 2 or 4: loads a set for text.
;; In: AL = 0 to 3 for <LoadCharacterSet>, and what it takes
.proc LoadSet
    mov ah, al
    call LoadCharacterSet
    jmp ReturnFromDisplay
.endproc

;; <SetCharacters> with AL = 3: chooses the blocks that text uses.
;; In: BL = <CHARACTER_BLOCKS>
.proc SetBlocks
    call ChooseBlocks
    jmp ReturnFromDisplay
.endproc

;; <SetCharacters> with AL = $10, $11, $12 or $14: loads a set and makes the rows fit it.
;; In: AL = $10 to $13, and what <LoadCharacterSet> takes
.proc LoadAndFit
    mov ah, al
    sub ah, $10
    call LoadCharacterSet
    jmp ReturnFromDisplay
.endproc

;; Loads a set of characters for text into a block of plane 2.
;; In: AH = 0 for shapes at DS:BP, 1 for the ROM's of 14 lines, 2 for those of 8, 3 for those of 16; BL = the block; for
;;     AH = 0, BH = the bytes of one, CX = how many, DX = the first character; bit 4 of AL = 1 to make the rows fit
;; Out: DS = 0
.proc LoadCharacterSet
    push ds
    push cx
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    mov cx, [CrtcPort]
    call OpenFonts
    pop cx
    pop ds
    cmp ah, 0
    je HaveSet
    mov bh, 14
    mov bp, TallFont-VGA_BASE
    cmp ah, 1
    je WholeSet
    mov bh, 8
    mov bp, SmallFont-VGA_BASE
    cmp ah, 2
    je WholeSet
    mov bh, 16
    mov bp, TextFont-VGA_BASE
    WholeSet:
    mov dx, 0
    mov cx, $0100
    push cs
    pop ds
    HaveSet:
    push ax
    and bl, $7F
    mov ax, PLANES_SEGMENT
    call LoadCharacters
    pop ax
    test al, $10
    je Loaded
    call FitCharacters
    Loaded:
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    mov cx, [CrtcPort]
    call CloseFonts
    call ShowPicture
    ret
.endproc

;; <SetCharacters> with AL = $20: chooses the upper 128 shapes of modes 4 to 6.
;; In: ES:BP = where they are
.proc ChooseUpperShapes
    sub al, $20                         ; has no use
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    cli
    mov [UpperFontVector], bp
    mov [UpperFontVector+2], es
    sti
    jmp ReturnFromDisplay
.endproc

;; <SetCharacters> with AL = $21 to $24: chooses the shapes for the graphics modes, and how many rows of them there are.
;; In: AL = $21 for a program's: ES:BP = where, CX = the bytes of one; $22, $23 or $24 for the ROM's of 14, 8 or 16
;;     lines; BL = the rows: 1 for 14, 2 for 25, 3 for 43, or 0 for the number in DL
.proc ChooseGraphicsSet
    sub al, $20
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    dec al
    je HaveSet

    ; The ROM's.
    push cs
    pop es
    dec al
    jne Not14
    mov cx, 14
    mov bp, TallFont-VGA_BASE
    jmps HaveSet
    Not14:
    dec al
    jne Not8
    mov cx, 8
    mov bp, SmallFont-VGA_BASE
    jmps HaveSet
    Not8:
    mov cx, 16
    mov bp, TextFont-VGA_BASE
    HaveSet:
    cli
    mov [FontVector], bp
    mov [FontVector+2], es
    sti
    mov [CharacterHeight], cx
    mov al, bl
    mov bx, RowCounts-VGA_BASE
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
    Done:
    jmp ReturnFromDisplay
.endproc

;; The rows, by the number that <ChooseGraphicsSet> takes. 0 isn't used.
RowCounts:
    .byte 0, 14, 25, 43

;; <SetCharacters> with AL = $30: tells about the characters' shapes.
;; In: BH = what to tell
;; Out: CX = the characters' lines, DL = the number of the last row, ES:BP = the address
.proc ReadAboutSets
    mov cx, [CharacterHeight]
    mov dl, [LastRow]
    cmp bh, 7
    ja ChooseGraphicsSet::Done
    cmp bh, 1
    ja InRom
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    or bh, bh
    jne GraphicsSet
    les bp, [UpperFontVector]
    jmps Return
    nop
    GraphicsSet:
    les bp, [FontVector]
    jmps Return
    nop

    ; The ones in the ROM.
    InRom:
    sub bh, 2
    mov bl, bh
    sub bh, bh
    shl bx, 1
    add bx, RomSets-VGA_BASE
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

;; Makes the text's rows as high as a new set's characters: the characters' height, the underline in mode 7, the cursor
;; on the two lines above the last one, or on the last two of characters with less than 14, the number of the last row,
;; the picture's last line and the length of a page.
;; In: BH = the characters' lines
;; Out: DS = 0
.proc FitCharacters
    cs
    mov ds, [ZeroSegment-VGA_BASE]
    mov al, bh
    xor ah, ah
    mov [CharacterHeight], ax
    dec al
    mov dx, [CrtcPort]
    mov ah, al
    mov al, CRTC_UNDERLINE
    cmp byte [DisplayMode], 7
    jne SetHeight
    out dx, ax
    SetHeight:
    push ax
    mov al, CRTC_LAST_LINE
    out dx, al
    inc dx
    in al, dx
    and al, $E0                         ; its other bits are the lines' doubling and more
    or ah, al
    dec dx
    mov al, CRTC_LAST_LINE
    out dx, ax
    pop ax
    mov cl, ah
    dec ah
    mov ch, ah
    cmp cl, 13
    jl HaveCursor
    sub cx, $0101
    HaveCursor:
    mov [CursorShape], cx
    mov al, CRTC_CURSOR_START
    call WriteCrtcPair

    ; AX = the mode's lines.
    mov ah, [DisplayMode]
    call FindTextLines
    mov bl, al
    mov ax, 200
    cmp bl, 0
    je HaveLines
    mov ax, 350
    cmp bl, 1
    je HaveLines
    mov ax, 400
    HaveLines:
    cwd
    div word [CharacterHeight]
    dec ax
    mov [LastRow], al
    inc al
    sub ah, ah

    ; The picture ends with the last full row.
    mul word [CharacterHeight]
    cmp bl, 0                           ; 200 lines are shown twice each
    jne HaveLast
    shl ax, 1
    HaveLast:
    dec ax
    mov dx, [CrtcPort]
    mov ah, al
    mov al, CRTC_LAST_SCAN_LINE
    out dx, ax

    ; A page has the rows and 256 bytes more.
    mov al, [LastRow]
    inc al
    mul byte [Columns]
    shl ax, 1
    add ax, $0100
    mov [PageLength], ax
    ret
.endproc
