; retrocore: style=strict
;; The display's services, INT 10h, for the Color/Graphics Monitor Adapter and the Monochrome Display Adapter. An
;; adapter with its own ROM, such as the EGA, puts its services in their place.

; The adapters, and the offsets of their ports from the 6845's.

;; The 6845 of the Color/Graphics Monitor Adapter.
COLOR_PORT = $3D4
;; The 6845 of the Monochrome Display Adapter.
MONOCHROME_PORT = $3B4
;; The mode's port.
DISPLAY_MODE = 4
;; The color's port.
DISPLAY_COLOR = 5
;; The status: bit 0 is on between the lines, and bit 3 between the pictures.
DISPLAY_STATUS = 6

;; The bit of the mode's port that turns the picture on.
PICTURE_ON = $08
;; The offset of a picture's odd lines.
ODD_LINES = $2000
;; The bytes of a picture's line.
LINE_BYTES = 80
;; The bytes of a row of characters in a picture, over its even and odd lines.
PICTURE_ROW = 320

; The 6845's registers.

;; The cursor's first line, and after it the last.
CURSOR_LINES = 10
;; The address where the screen starts, and after it the low byte.
SCREEN_START = 12
;; The cursor's address, and after it the low byte.
CURSOR_ADDRESS = 14

; The offsets in the table of modes, to which vector 1Dh points.

;; The screens' sizes in bytes, by the modes' pairs.
TABLE_SIZES = 64
;; The columns of each mode.
TABLE_COLUMNS = 72
;; What goes to the mode's port for each mode.
TABLE_MODES = 80

;; The display's services: INT 10h.
;; In: AH = the service
.proc DisplayService
    cmp ah,$13
    ja None
    EnterService
    sti
    cmp byte [DisplayMode],7
    mov bx,$B800
    jne Color
    mov bx,$B000
    Color:
    mov es,bx
    mov bl,ah
    sub bh,bh
    shl bx,1
    cs
    mov di,[bx + Services - ROM_BASE]
    mov bx,[bp+Caller::BL_BYTE]
    call di
    LeaveService
    None:
    iret

    ;; The services' routines. Each gets the caller's registers but DI, BP, which has the <Caller>, DS, which is the
    ;; variables' segment, and ES, the display's.
    Services:
    .word SetDisplayMode - ROM_BASE, SetCursorLines - ROM_BASE, SetCursor - ROM_BASE, ReadCursor - ROM_BASE
    .word ReadPen - ROM_BASE, SetPage - ROM_BASE, ScrollUp - ROM_BASE, ScrollDown - ROM_BASE
    .word ReadCharacter - ROM_BASE, WriteCharacter - ROM_BASE, WriteCharacter - ROM_BASE, SetColor - ROM_BASE
    .word WriteDot - ROM_BASE, ReadDot - ROM_BASE, Teletype - ROM_BASE, ReadDisplayMode - ROM_BASE
    .word NoDisplayService - ROM_BASE, NoDisplayService - ROM_BASE, NoDisplayService - ROM_BASE
    .word WriteText - ROM_BASE
.endproc

;; A service that only later adapters have.
.proc NoDisplayService
    ret
.endproc

;; Writes a word to two of the 6845's registers.
;; In: AL = the first register, for the high byte
;;     BX = the word
;; Keeps: BX, CX, SI, DI
.proc WriteDisplayPair
    mov dx,[DisplayPort]
    mov ah,bh
    out dx,ax
    inc al
    mov ah,bl
    out dx,ax
    ret
.endproc

;; Sets a mode: AH 0. The Monochrome Display Adapter has only mode 7, and the other adapter the modes before it.
;; In: AL = the mode
.proc SetDisplayMode
    mov dx,COLOR_PORT
    mov ah,[Equipment]
    and ah,$30
    cmp ah,$30
    jne Color
    mov dx,MONOCHROME_PORT
    mov al,7
    jmps Known
    Color:
    cmp al,7
    jb Known
    ret

    Known:
    mov [DisplayPort],dx
    mov [DisplayMode],al
    push ds
    sub bx,bx
    mov ds,bx
    lds si,[$1D * 4]
    mov bl,al

    ; The picture is off until all is set.
    push dx
    add dx,DISPLAY_MODE
    mov ah,[bx+si+TABLE_MODES]
    mov al,ah
    and al,~PICTURE_ON & $FF
    out dx,al
    pop dx

    ; The 6845's 16 registers.
    cs
    mov cl,[bx + ModeKinds - ROM_BASE]
    sub ch,ch
    push si
    add si,cx
    push ax
    sub al,al
    NextRegister:
    mov ah,[si]
    inc si
    out dx,ax
    inc al
    cmp al,16
    jb NextRegister
    mov cx,[si - 16 + CURSOR_LINES]
    pop ax
    pop si
    mov dl,[bx+si+TABLE_COLUMNS]
    and bl,$FE
    mov si,[bx+si+TABLE_SIZES]
    pop ds
    mov [ModeRegister],ah
    sub dh,dh
    mov [Columns],dx
    mov [PageSize],si
    xchg cl,ch
    mov [CursorLines],cx

    ; The variables of the pages, which begin again at the top.
    push es
    push ds
    pop es
    sub ax,ax
    mov [PageStart],ax
    mov [DisplayPage],al
    mov di,CursorPlaces
    mov cx,8
    rep
    stosw
    pop es

    ; Clear the memory, with spaces for text.
    mov bx,$B800
    mov cx,$2000
    mov al,[DisplayMode]
    cmp al,7
    jne NotMonochrome
    mov bx,$B000
    mov cx,$0800
    NotMonochrome:
    mov es,bx
    call IsPicture
    mov ax,0
    jc Clear
    mov ax,$0720
    Clear:
    sub di,di
    rep
    stosw

    ; Colors, and then the picture.
    mov ah,$30
    cmp byte [DisplayMode],6
    jne NotFine
    mov ah,$3F
    NotFine:
    mov [ColorRegister],ah
    mov dx,[DisplayPort]
    add dx,DISPLAY_MODE
    mov al,[ModeRegister]
    out dx,al
    inc dx
    mov al,ah
    out dx,al
    ret

    ;; Where each mode's registers are in the table.
    ModeKinds:
    .byte 0, 0, 16, 16, 32, 32, 32, 48
.endproc

;; Says whether the mode has dots rather than characters.
;; Out: carry = set for modes 4, 5 and 6
;; Keeps: AX, BX, CX, DX, BP, SI, DI
.proc IsPicture
    cmp byte [DisplayMode],7
    jae No
    cmp byte [DisplayMode],4
    cmc
    ret
    No:
    clc
    ret
.endproc

;; Sets the cursor's first and last lines: AH 1.
;; In: CX = the lines
.proc SetCursorLines
    mov [CursorLines],cx
    mov bx,cx
    mov al,CURSOR_LINES
    jmp WriteDisplayPair
.endproc

;; Moves a page's cursor: AH 2.
;; In: BH = the page
;;     DX = the row and the column
.proc SetCursor
    mov bl,bh
    sub bh,bh
    and bl,7
    mov al,bl
    shl bx,1
    mov [bx+CursorPlaces],dx
    cmp al,[DisplayPage]
    jne Hidden
    jmp ShowCursor
    Hidden:
    ret
.endproc

;; Puts the 6845's cursor in the active page's place.
;; In: DX = the row and the column
;; Keeps: CX, DX, SI
.proc ShowCursor
    push dx
    mov al,dh
    mul byte [Columns]
    sub dh,dh
    add ax,dx
    mov bx,[PageStart]
    shr bx,1
    add bx,ax
    mov al,CURSOR_ADDRESS
    call WriteDisplayPair
    pop dx
    ret
.endproc

;; Returns a page's cursor: AH 3.
;; In: BH = the page
.proc ReadCursor
    call PlaceOfPage
    mov [bp+Caller::DL_BYTE],dx
    mov cx,[CursorLines]
    mov [bp+Caller::CL_BYTE],cx
    ret
.endproc

;; Gets a page's cursor.
;; In: BH = the page
;; Out: DX = the row and the column
;; Keeps: AX, BX, CX, BP, SI, DI
.proc PlaceOfPage
    push bx
    mov bl,bh
    and bx,7
    shl bx,1
    mov dx,[bx+CursorPlaces]
    pop bx
    ret
.endproc

;; Says that there is no light pen: AH 4.
.proc ReadPen
    mov byte [bp+Caller::AH_BYTE],0
    ret
.endproc

;; Shows a page: AH 5.
;; In: AL = the page
.proc SetPage
    and al,7
    mov [DisplayPage],al
    sub ah,ah
    mul word [PageSize]
    mov [PageStart],ax
    mov bx,ax
    shr bx,1
    mov al,SCREEN_START
    call WriteDisplayPair
    mov bh,[DisplayPage]
    call PlaceOfPage
    jmp ShowCursor
.endproc

;; Scrolls a window of the active page up: AH 6.
;; In: AL = the rows, or 0 for all
;;     BH = the blank rows' attribute
;;     CX = the window's first row and column
;;     DX = its last row and column
.proc ScrollUp
    mov ah,1
    jmps Scroll
.endproc

;; Scrolls a window of the active page down: AH 7. The registers are as for <ScrollUp>.
.proc ScrollDown
    mov ah,-1 & $FF
    ; Falls into Scroll.
.endproc

;; Scrolls a window.
;; In: AH = 1 for up, FFh for down
;;     AL, BH, CX, DX = as for <ScrollUp>
.proc Scroll
    ; Keep the window on the screen.
    cmp dl,[Columns]
    jb InColumns
    mov dl,[Columns]
    dec dl
    InColumns:
    cmp dh,25
    jb InRows
    mov dh,24
    InRows:
    sub dl,cl
    jb Done
    inc dl
    mov bl,dh
    sub dh,ch
    jb Done
    inc dh

    ; Down begins at the bottom. DH becomes the rows that move, and AL those that are blank.
    or ah,ah
    jns FromTop
    mov ch,bl
    FromTop:
    or al,al
    jz All
    cmp al,dh
    jb Some
    All:
    mov al,dh
    Some:
    sub dh,al
    call HidePicture

    ; BL is how far away a row comes from.
    mov bl,al
    push ax
    imul ah
    mov bl,al
    pop ax
    or dh,dh
    jz Blank
    Move:
    call MoveRow
    add ch,ah
    dec dh
    jnz Move
    Blank:
    call BlankRow
    add ch,ah
    dec al
    jnz Blank
    call ShowPicture
    Done:
    ret
.endproc

;; Turns the picture off between two pictures, on an adapter that shows snow when its memory is used in 80 columns.
;; Keeps: AX, BX, CX, DX, BP, SI, DI
.proc HidePicture
    push ax
    push dx
    call HasSnow
    jne Done
    mov dx,COLOR_PORT + DISPLAY_STATUS
    Wait:
    in al,dx
    test al,$08
    jz Wait
    mov al,[ModeRegister]
    and al,~PICTURE_ON & $FF
    mov dx,COLOR_PORT + DISPLAY_MODE
    out dx,al
    Done:
    pop dx
    pop ax
    ret
.endproc

;; Turns the picture on again after <HidePicture>.
;; Keeps: AX, BX, CX, DX, BP, SI, DI
.proc ShowPicture
    push ax
    push dx
    call HasSnow
    jne Done
    mov al,[ModeRegister]
    mov dx,COLOR_PORT + DISPLAY_MODE
    out dx,al
    Done:
    pop dx
    pop ax
    ret
.endproc

;; Says whether the mode is one that shows snow: 2 or 3.
;; Out: zero = set when it is
;;      AL = changed
.proc HasSnow
    mov al,[DisplayMode]
    and al,$FE
    cmp al,2
    ret
.endproc

;; Gets a character's place in the display's memory.
;; In: CH = the row
;;     CL = the column
;;     DI = the page's first byte
;; Out: DI = the offset
;; Keeps: AX, BX, CX, DX, BP, SI
.proc PlaceOf
    push ax
    push cx
    call IsPicture
    jc Picture
    mov al,ch
    mul byte [Columns]
    sub ch,ch
    add ax,cx
    shl ax,1
    jmps Add
    Picture:
    push dx
    mov al,ch
    sub ah,ah
    mov dx,PICTURE_ROW
    mul dx
    pop dx
    sub ch,ch
    cmp byte [DisplayMode],6
    je Fine
    add ax,cx
    Fine:
    add ax,cx
    Add:
    add di,ax
    pop cx
    pop ax
    ret
.endproc

;; Copies a row of a window.
;; In: BL = how many rows after it the other one is, with a sign
;;     CH = the row to write
;;     CL = the first column
;;     DL = the columns
;;     ES = the display's segment
;; Keeps: AX, BX, CX, DX, BP, SI, DI, DS, ES
.proc MoveRow
    pusha
    mov di,[PageStart]
    call PlaceOf
    mov si,di
    add ch,bl
    mov di,[PageStart]
    call PlaceOf
    xchg si,di
    call RowBytes
    push ds
    push es
    pop ds
    jc Picture
    rep
    movsw
    jmps Done

    ; Eight lines, in pairs of an even and an odd one.
    Picture:
    mov bx,cx
    mov dx,4
    NextLines:
    push si
    push di
    rep
    movsb
    pop di
    pop si
    push si
    push di
    add si,ODD_LINES
    add di,ODD_LINES
    mov cx,bx
    rep
    movsb
    pop di
    pop si
    mov cx,bx
    add si,LINE_BYTES
    add di,LINE_BYTES
    dec dx
    jnz NextLines
    Done:
    pop ds
    popa
    ret
.endproc

;; Gets the length of a row.
;; In: DL = the columns
;; Out: CX = the words of text, or the bytes of a picture's line
;;      carry = set for a picture
.proc RowBytes
    mov cl,dl
    sub ch,ch
    call IsPicture
    jnc Done
    cmp byte [DisplayMode],6
    je Fine
    shl cx,1
    Fine:
    stc
    Done:
    ret
.endproc

;; Clears a row of a window with the caller's attribute.
;; In: CH = the row
;;     CL = the first column
;;     DL = the columns
;;     BH = the attribute
;;     ES = the display's segment
;; Keeps: AX, BX, CX, DX, BP, SI, DI
.proc BlankRow
    pusha
    mov di,[PageStart]
    call PlaceOf
    mov ah,bh
    call RowBytes
    jc Picture
    mov al,' '
    rep
    stosw
    jmps Done
    Picture:
    mov al,ah
    mov bx,cx
    mov dx,4
    NextLines:
    push di
    rep
    stosb
    pop di
    push di
    add di,ODD_LINES
    mov cx,bx
    rep
    stosb
    pop di
    mov cx,bx
    add di,LINE_BYTES
    dec dx
    jnz NextLines
    Done:
    popa
    ret
.endproc

;; Gets the place of a page's cursor in the display's memory.
;; In: BH = the page
;; Out: DI = the offset
;; Keeps: AX, BX, CX, SI
.proc PlaceOfCursor
    push ax
    push cx
    call PlaceOfPage
    mov cx,dx
    sub di,di
    call IsPicture
    jc Add
    mov al,bh
    and ax,7
    mul word [PageSize]
    mov di,ax
    Add:
    call PlaceOf
    pop cx
    pop ax
    ret
.endproc

;; Waits, in the modes with snow, for the end of a line, with interrupts off.
;; Keeps: AX, BX, CX, DX, BP, SI, DI
.proc WaitLine
    push ax
    push dx
    call HasSnow
    jne Done
    mov dx,COLOR_PORT + DISPLAY_STATUS
    sti
    Inside:
    in al,dx
    test al,$01
    jnz Inside
    cli
    Outside:
    in al,dx
    test al,$01
    jz Outside
    Done:
    pop dx
    pop ax
    ret
.endproc

;; Returns the character at a page's cursor, and its attribute: AH 8.
;; In: BH = the page
.proc ReadCharacter
    call PlaceOfCursor
    call IsPicture
    jc Picture
    call WaitLine
    es
    mov ax,[di]
    sti
    mov [bp+Caller::AL_BYTE],ax
    ret

    ; Make the dots' eight bytes, and look for them in the characters.
    Picture:
    sub sp,8
    mov si,sp
    mov cx,4
    NextLines:
    call ReadDots
    ss
    mov [si],al
    add di,ODD_LINES
    call ReadDots
    ss
    mov [si+1],al
    add di,LINE_BYTES - ODD_LINES
    inc si
    inc si
    loop NextLines
    push ds
    push es
    push ss
    pop ds
    sub si,8
    push cs
    pop es
    mov di,PictureCharacters - ROM_BASE
    sub al,al
    call FindCharacter
    je Found
    sub di,di
    mov es,di
    es
    les di,[$1F * 4]
    mov ax,es
    or ax,di
    mov al,0
    jz Found
    mov al,$80
    call FindCharacter
    je Found
    mov al,0
    Found:
    pop es
    pop ds
    add sp,8
    mov [bp+Caller::AL_BYTE],al
    ret

    ;; Looks for a character. In: AL = the first one, DS:SI = its dots, ES:DI = the characters' dots. Out: AL = the
    ;; character, and zero is set when it is there.
    FindCharacter:
    mov cx,128
    NextCharacter:
    push cx
    push si
    push di
    mov cx,4
    repe
    cmpsw
    pop di
    pop si
    pop cx
    je IsHere
    inc al
    add di,8
    loop NextCharacter
    or si,si
    IsHere:
    ret
.endproc

;; Reads a line of a character's dots, each on that has any color.
;; In: ES:DI = their place
;; Out: AL = the dots
;; Keeps: CX, BP, SI, DI
.proc ReadDots
    es
    mov ax,[di]
    cmp byte [DisplayMode],6
    je Done
    xchg al,ah
    mov bx,ax
    shr bx,1
    or ax,bx
    mov bl,8

    ; Of each pair of bits, the low one says whether the dot is on.
    Next:
    shl ax,1
    shl ax,1
    rcl dl,1
    dec bl
    jnz Next
    mov al,dl
    Done:
    ret
.endproc

;; Writes characters at a page's cursor: AH 9, and AH 0Ah, which leaves the attributes of text.
;; In: AL = the character
;;     AH = 9 or 0Ah
;;     BH = the page
;;     BL = the attribute or the color
;;     CX = how many
.proc WriteCharacter
    call PlaceOfCursor
    call IsPicture
    jnc Text
    jmp WritePictureCharacter
    Text:
    jcxz Done
    cmp ah,$0A
    mov ah,bl
    je Alone
    Next:
    call WaitLine
    stosw
    sti
    loop Next
    Done:
    ret
    Alone:
    call WaitLine
    stosb
    sti
    inc di
    loop Alone
    ret
.endproc

;; Writes characters as dots.
;; In: AL = the character
;;     BL = the color, with bit 7 set to change the dots that are there
;;     CX = how many
;;     ES:DI = the place
.proc WritePictureCharacter
    or cx,cx
    jnz Some
    ret
    Some:
    push ds
    push bp

    ; DL is the color four times, and DH the mode, with bit 7 as the caller gave it.
    mov dh,[DisplayMode]
    mov dl,bl
    and dl,$80
    or dh,dl
    mov ah,$55
    push ax
    mov al,bl
    and al,$03
    mul ah
    mov dl,al
    pop ax

    ; The characters from 128 on are where vector 1Fh points.
    sub ah,ah
    shl al,1
    jc High
    push cs
    pop ds
    mov si,PictureCharacters - ROM_BASE
    jmps AddPlace
    High:
    sub si,si
    mov ds,si
    lds si,[$1F * 4]
    AddPlace:
    shl ax,2
    add si,ax
    mov bp,si

    NextCharacter:
    push cx
    push di
    mov si,bp
    mov cx,8
    NextLine:
    lodsb
    test dh,$02
    jnz Fine

    ; Each dot becomes two bits with the color.
    mov ah,al
    and ah,$0F
    shr al,4
    mov bx,DoubledBits - ROM_BASE
    cs
    xlat
    and al,dl
    xchg al,ah
    cs
    xlat
    and al,dl
    xchg al,ah
    test dh,$80
    jnz Change
    es
    mov [di],ax
    jmps Written
    Change:
    es
    xor [di],ax
    jmps Written
    Fine:
    test dh,$80
    jnz ChangeFine
    es
    mov [di],al
    jmps Written
    ChangeFine:
    es
    xor [di],al

    ; The next line is an odd one, or the next even one.
    Written:
    add di,ODD_LINES
    test di,ODD_LINES
    jnz Odd
    sub di,(ODD_LINES * 2) - LINE_BYTES
    Odd:
    loop NextLine
    pop di
    pop cx
    inc di
    test dh,$02
    jnz IsNext
    inc di
    IsNext:
    loop NextCharacter
    pop bp
    pop ds
    ret

    ;; Four dots as four pairs of bits.
    DoubledBits:
    .byte $00, $03, $0C, $0F, $30, $33, $3C, $3F, $C0, $C3, $CC, $CF, $F0, $F3, $FC, $FF
.endproc

;; Sets the border or a picture's background, or the other colors of a picture: AH 0Bh.
;; In: BH = 0 for the border or the background, which BL has
;;     BH = 1 for the colors: green, red and brown with BL 0, and cyan, magenta and white with 1
.proc SetColor
    mov al,[ColorRegister]
    or bh,bh
    jnz Palette
    and al,$E0
    and bl,$1F
    or al,bl
    jmps Set
    Palette:
    and al,$DF
    test bl,1
    jz Set
    or al,$20
    Set:
    mov [ColorRegister],al
    mov dx,[DisplayPort]
    add dx,DISPLAY_COLOR
    out dx,al
    ret
.endproc

;; Gets a dot's place.
;; In: CX = the column
;;     DX = the row
;; Out: DI = the byte
;;      CL = how far left the dot's bits are in it
;;      AH = the dot's bits, not moved
.proc PlaceOfDot
    mov ax,dx
    shr al,1
    mov ah,LINE_BYTES
    mul ah
    mov di,ax
    test dl,1
    jz Even
    add di,ODD_LINES
    Even:
    mov bx,cx
    not cl
    cmp byte [DisplayMode],6
    je Fine
    shr bx,2
    and cl,$03
    shl cl,1
    mov ah,$03
    jmps Add
    Fine:
    shr bx,3
    and cl,$07
    mov ah,$01
    Add:
    add di,bx
    ret
.endproc

;; Writes a dot: AH 0Ch.
;; In: AL = the color, with bit 7 set to change the dot that is there
;;     CX = the column
;;     DX = the row
.proc WriteDot
    push ax
    call PlaceOfDot
    pop bx
    mov al,bl
    and al,ah
    shl al,cl
    shl ah,cl
    test bl,$80
    jnz Change
    not ah
    es
    and [di],ah
    es
    or [di],al
    ret
    Change:
    es
    xor [di],al
    ret
.endproc

;; Returns a dot: AH 0Dh.
;; In: CX = the column
;;     DX = the row
.proc ReadDot
    call PlaceOfDot
    es
    mov al,[di]
    shr al,cl
    and al,ah
    mov [bp+Caller::AL_BYTE],al
    ret
.endproc

;; Writes a character at the active page's cursor, and moves it: AH 0Eh.
;; In: AL = the character
;;     BL = the color in a picture
.proc Teletype
    mov bh,[DisplayPage]
    call PlaceOfPage
    cmp al,13
    je Return
    cmp al,10
    je LineFeed
    cmp al,8
    je Back
    cmp al,7
    jne Write
    jmp Beep

    Return:
    mov dl,0
    jmps Place
    Back:
    or dl,dl
    jz Place
    dec dl
    Place:
    mov bh,[DisplayPage]
    jmp SetCursor

    Write:
    push dx
    mov cx,1
    mov ah,$0A
    call WriteCharacter
    pop dx
    inc dl
    cmp dl,[Columns]
    jb Place
    mov dl,0
    LineFeed:
    inc dh
    cmp dh,25
    jb Place

    ; The new row has the attribute of the last one where the cursor is now, or no dots.
    mov dh,24
    call Place
    mov bh,[DisplayPage]
    call PlaceOfCursor
    mov bh,0
    call IsPicture
    jc Scroll
    call WaitLine
    es
    mov bh,[di+1]
    sti
    Scroll:
    mov al,1
    sub cx,cx
    mov dh,24
    mov dl,[Columns]
    dec dl
    jmp ScrollUp
.endproc

;; Sounds the speaker for a quarter of a second.
.proc Beep
    mov cx,250000 / 15
    ; Falls into Sound.
.endproc

;; Sounds the speaker.
;; In: CX = how long, in refreshes of 15 microseconds
;; Keeps: BX, DX
.proc Sound
    mov al,$B6
    out TIMER + 3,al
    mov al,$33
    out TIMER + 2,al
    mov al,$05
    out TIMER + 2,al
    in al,PORT_B
    push ax
    or al,$03
    out PORT_B,al
    Wait:
    call WaitRefresh
    loop Wait
    pop ax
    out PORT_B,al
    ret
.endproc

;; Returns the mode, its columns and the active page: AH 0Fh.
.proc ReadDisplayMode
    mov al,[DisplayMode]
    mov ah,[Columns]
    mov [bp+Caller::AL_BYTE],ax
    mov al,[DisplayPage]
    mov [bp+Caller::BH_BYTE],al
    ret
.endproc

;; Writes a text: AH 13h.
;; In: AL = bit 0 to move the cursor, and bit 1 when an attribute follows each character
;;     BH = the page
;;     BL = the attribute
;;     CX = the characters
;;     DX = the row and the column
;;     the caller's ES:BP = the text
.proc WriteText
    push dx
    call PlaceOfPage
    mov di,dx
    pop dx
    mov es,[bp+Caller::ES_WORD]
    mov si,[bp+Caller::BP_WORD]
    jcxz End
    Next:
    mov ah,2
    int $10
    es
    lodsb
    test byte [bp+Caller::AL_BYTE],$02
    jz HasAttribute
    es
    mov bl,[si]
    inc si
    HasAttribute:
    push cx
    cmp al,7
    je Control
    cmp al,8
    je Control
    cmp al,10
    je Control
    cmp al,13
    je Control
    mov cx,1
    mov ah,9
    int $10
    inc dl
    cmp dl,[Columns]
    jb Written
    mov dl,0
    inc dh
    cmp dh,25
    jb Written
    mov dh,24

    ; The cursor is still at the character, whose attribute the new row gets.
    push dx
    mov ax,$0E0A
    int $10
    pop dx
    jmps Written

    ; These go to the page that shows, whichever has the text, as with IBM's.
    Control:
    mov ah,$0E
    int $10
    mov ah,3
    int $10
    Written:
    pop cx
    loop Next
    End:
    test byte [bp+Caller::AL_BYTE],$01
    jnz Move
    mov dx,di
    Move:
    mov ah,2
    int $10
    ret
.endproc
