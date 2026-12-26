; retrocore: style=strict

;; The Keyboard Adventure: a man who shows the keyboard's keys. Esc starts it when Cassette BASIC has just started, and
;; two of the ROM's tests are the same without the first picture.

;; Starts the Keyboard Adventure. Nothing comes back from here, but a restart of the machine.
.proc StartAdventure
    jmps FirstPicture
    nop
.endproc

;; The test of the PCjr's own keyboard. It ends when Shift and F9 have been pressed, with Fn, or Fn and Break, once all
;; of the keys are done.
.proc TestKeyboard62
    jmps ShowKeyboard62
    nop
.endproc

;; The test of a keyboard with the PC's 83 keys. It ends as <TestKeyboard62> does.
.proc TestKeyboard83
    jmps ShowKeyboard83
    nop
.endproc

;; <PlayTune> for programs in other segments.
.proc PlayTuneFar
    call PlayTune
    retf
.endproc

;; What some interrupts do while the Adventure runs.
.proc IgnoreInterrupt
    iret
.endproc

;; The part of <TestKeyboard62> that sets it up.
.proc ShowKeyboard62
    mov ax, ADVENTURE_DATA
    mov es, ax
    es
    mov byte [PcKeyboard], 0
    es
    mov byte [TestMode], $FF
    jmp ShowKeyboard
.endproc

;; The part of <TestKeyboard83> that sets it up.
.proc ShowKeyboard83
    mov ax, ADVENTURE_DATA
    mov es, ax
    es
    mov byte [PcKeyboard], 1
    es
    mov byte [TestMode], $FF
    jmp ShowKeyboard
.endproc

;; The first picture: a box, a man, and a small piece at the left edge, which opens the box from above and below. The
;; arrow keys move the man. In the box he falls to the second picture, <ShowKeyboard>. The display's 32K hold two
;; pictures of 16K: the one that shows and the one that is being drawn.
.proc FirstPicture
    mov ax, $0030
    mov ss, ax
    mov sp, $0100
    mov ax, ADVENTURE_DATA
    mov es, ax
    mov ax, cs
    mov ds, ax
    call BuildMen
    mov ax, 4
    int $10                             ; 320 by 200 dots with four colors
    call ClearPictures
    mov ah, 11
    mov bx, 1                           ; the third palette's green, red and brown
    int $10
    mov ah, 11
    mov bx, $0100                       ; a black background
    int $10
    mov bx, $0303
    mov ax, $0583
    int $10                             ; both the shown 16K and the CPU's are the last
    mov al, 0
    mov cx, $04E2                       ; the variables, up to <OldBreakVector>
    mov di, 0

    ; The font, the interrupt for each tick, Break and Print Screen are the Adventure's now.
    rep
    stosb
    mov bx, IgnoreInterrupt-ROM_BASE
    push ds
    sub ax, ax
    mov ds, ax
    mov dx, AdventureFont-ROM_BASE
    mov ax, cs
    mov di, [FontVector]
    mov si, [FontVector+2]
    mov [FontVector], dx
    mov [FontVector+2], ax
    mov [TickVector], bx
    mov [TickVector+2], ax
    mov [PrintScreenVector], bx
    mov [PrintScreenVector+2], ax
    mov [BreakVector], bx
    mov [$006E], ax
    pop ds
    es
    mov [OldFontOffset], di
    es
    mov [OldFontSegment], si
    es
    mov byte [TextColor], 2
    push es
    mov ax, MUSIC_DATA
    mov es, ax
    es
    mov byte [MusicState], 0
    pop es

    ; The box: a line of 19 characters above and below, and then its sides.
    mov cl, 2
    mov bp, BoxLines-ROM_BASE
    NextLine:
    ds
    mov dx, [bp+0]
    mov ah, 2
    mov bh, 0
    int $10
    push cx
    ds
    mov cx, [bp+2]
    NextDash:
    mov al, $80
    call PrintOnBoth
    inc dl
    mov ah, 2
    int $10
    loop NextDash
    pop cx
    add bp, 4
    loop NextLine
    mov ah, 2
    mov dx, $080C
    int $10
    mov al, $82
    call PrintOnBoth
    mov cl, 2
    mov bp, BoxSides-ROM_BASE
    NextSide:
    ds
    mov dx, [bp+0]
    mov ah, 2
    int $10
    push cx
    ds
    mov cx, [bp+2]
    NextBar:
    mov al, $81
    call PrintOnBoth
    inc dh
    mov ah, 2
    int $10
    loop NextBar
    pop cx
    add bp, 4
    loop NextSide
    mov ah, 2
    mov dx, $101F
    int $10
    mov al, $83
    call PrintOnBoth
    mov ah, 2
    mov dx, $0603
    int $10
    mov al, $84
    call PrintOnBoth
    es
    mov word [Behind1Place], 0          ; neither place has a man
    es
    mov word [Behind2Place], 0
    mov bx, DropTune-ROM_BASE           ; to the middle, at the top
    call PlayTune

    ; He comes down 40 rows.
    mov dx, $0022
    mov cx, 40
    call WalkDown
    call StopTune
    mov cx, $4000
    Wait:
    loop Wait
    mov al, 9
    out BoardControl, al
    mov bx, 64
    mov cx, 32
    call MakeSound

    ; The man is at the piece in one of these places: DH is his row, of four lines, and DL his column.
    NextKey:
    mov ah, 0
    int $16
    mov ch, ah
    es
    mov byte [OnKeyboard], 0
    call MoveMan
    cmp dx, $0700
    je TakePiece
    cmp dx, $0900
    je TakePiece
    cmp dx, $0601
    je TakePiece
    cmp dx, $0A01
    je TakePiece
    cmp dx, $0B01
    je TakePiece
    cmp dx, $0C01
    je TakePiece
    cmp dx, $0602
    je TakePiece
    cmp dx, $0702
    je TakePiece
    cmp dx, $0802
    je TakePiece
    cmp dx, $0902
    je TakePiece
    cmp dx, $0A02
    je TakePiece
    jmps CheckInside
    nop

    ; The piece goes from both pictures, and then the box's line above the middle.
    TakePiece:
    es
    mov byte [BoxOpen], 1
    push dx
    call RestoreBackground
    mov ah, 2
    mov dx, $0603
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    call SaveBackground
    mov bp, Man
    call DrawMan
    call RestoreBackground
    mov ah, 2
    mov dx, $0603
    mov bh, 0
    int $10
    mov al, ' '
    call PrintOnBoth
    mov ah, 2
    mov dx, $0814
    mov bh, 0
    int $10
    mov cx, 3
    OpenTop:
    mov al, ' '
    call PrintOnBoth
    inc dl
    mov ah, 2
    mov bh, 0
    int $10
    loop OpenTop
    pop dx
    call SaveBackground
    mov bp, ManRight2
    call DrawMan
    jmp NextKey
    CheckInside:
    cmp dh, 17                          ; in the box's middle?
    jne ToNextKey
    cmp dl, 19
    je Fall
    ToNextKey:
    jmp NextKey
    Fall:
    call ClearPictures
    mov bx, FirstTune-ROM_BASE
    call PlayTune
    mov ax, 4
    int $10
    mov ah, 11
    mov bx, $0100
    int $10
    mov cx, 9
    mov dx, 0

    ; He falls through nine backgrounds.
    FallFurther:
    push cx
    push dx
    mov ah, 11
    mov bx, cx
    int $10
    pop dx
    push dx
    mov cx, 40
    call WalkDown
    call RestoreBackground
    pop dx
    add dx, 4
    pop cx
    loop FallFurther
    es
    mov di, [OldFontOffset]             ; the font as it was
    es
    mov si, [OldFontSegment]
    push ds
    sub ax, ax
    mov ds, ax
    mov [FontVector], di
    mov [FontVector+2], si
    pop ds
    call ShowKeyboard
    call ClearPictures
    jmp FirstPicture                    ; after the second picture, all over again
.endproc

;; Moves the man by an arrow key, if there is room. In the first picture the box is in his way, and in both the
;; picture's edges.
;; In: AH = the key's scan code, DX = his row and column
;; Out: DX = his new row and column, for an arrow key
.proc MoveMan
    cmp ah, 72                          ; up
    jne CheckDown
    jmp GoUp
    CheckDown:
    cmp ah, 80                          ; down
    jne CheckSides
    jmp GoDown
    CheckSides:
    cmp ah, 75                          ; left
    je GoLeft
    cmp ah, 77                          ; right
    je GoRight
    ret
    GoRight:
    cmp dl, 35
    jl CheckBoxRight
    jmp Blocked
    CheckBoxRight:
    es
    cmp byte [OnKeyboard], 0
    jne StepToRight
    cmp dl, 8
    jl StepToRight
    cmp dl, 30
    jge StepToRight
    cmp dh, 8
    jle StepToRight
    cmp dh, 32
    jge StepToRight
    jmp Blocked
    StepToRight:
    call RestoreBackground
    add dl, 1
    es
    cmp byte [StepRight], 0
    je SecondStepRight
    es
    mov byte [StepRight], 0
    call SaveBackground
    mov bp, ManRight1
    call DrawMan
    mov bx, 5
    mov cx, 128
    call MakeSound
    ret
    SecondStepRight:
    call SaveBackground
    mov bp, ManRight2
    call DrawMan
    mov bx, 2
    mov cx, 128
    call MakeSound
    es
    mov byte [StepRight], 1
    ret
    GoLeft:
    cmp dl, 0
    jg CheckBoxLeft
    jmp Blocked
    CheckBoxLeft:
    es
    cmp byte [OnKeyboard], 0
    jne StepToLeft
    cmp dl, 30
    jg StepToLeft
    cmp dl, 8
    jle StepToLeft
    cmp dh, 8
    jle StepToLeft
    cmp dh, 32
    jge StepToLeft
    jmp Blocked
    StepToLeft:
    call RestoreBackground
    sub dl, 1
    es
    cmp byte [StepLeft], 0
    je SecondStepLeft
    es
    mov byte [StepLeft], 0
    call SaveBackground
    mov bp, ManLeft2
    call DrawMan
    mov bx, 5
    mov cx, 128
    call MakeSound
    ret
    SecondStepLeft:
    call SaveBackground
    mov bp, ManLeft1
    call DrawMan
    mov bx, 2
    mov cx, 128
    call MakeSound
    es
    mov byte [StepLeft], 1
    ret
    GoUp:
    cmp dh, 0
    jne CheckBoxUp
    jmp Blocked
    CheckBoxUp:
    es
    cmp byte [OnKeyboard], 0
    jne StepUp
    cmp dh, 32
    jg StepUp
    cmp dh, 8
    jle StepUp
    cmp dl, 8
    jle StepUp
    cmp dl, 30
    jge StepUp
    es
    cmp byte [BoxOpen], 0
    je ToBlocked                        ; only in the middle, with the piece
    cmp dl, 19
    je StepUp
    ToBlocked:
    jmp Blocked
    StepUp:
    call RestoreBackground
    dec dh

    ; The secret begins here: up into the box from below.
    cmp dx, $1113
    jne DrawUp
    es
    mov byte [SecretBegun], $B3
    DrawUp:
    call SaveBackground
    mov bp, Man
    call DrawMan

    ; The fourth step of the secret, with the man at one place and an empty line: the mark between the two words goes.
    es
    cmp byte [Letter3], 0
    je Return
    mov bx, TypedLine
    es
    mov al, [bx]
    cmp al, 0
    jne Return
    cmp dx, $1B18
    jne Return
    push dx
    mov ah, 3
    mov bh, 0
    int $10
    push dx
    mov dx, $0D13
    mov ah, 2
    mov bh, 0
    int $10
    mov al, ' '
    es
    mov byte [AllDone], 0
    call PrintOnBoth
    es
    mov byte [AllDone], 1
    es
    mov byte [Letter4], 1
    pop dx
    mov ah, 2
    mov bh, 0
    int $10
    pop dx
    Return:
    ret
    GoDown:
    cmp dh, 40
    jne CheckBoxDown
    jmp Blocked
    CheckBoxDown:
    es
    cmp byte [OnKeyboard], 0
    jne StepDown
    cmp dh, 8
    jl StepDown
    cmp dh, 32
    jge StepDown
    cmp dl, 8
    jle StepDown
    cmp dl, 30
    jge StepDown
    es
    cmp byte [BoxOpen], 0
    je ToBlockedToo
    cmp dl, 19                          ; only in the middle, with the piece
    je StepDown
    ToBlockedToo:
    jmps Blocked
    nop
    StepDown:
    call RestoreBackground
    inc dh
    call SaveBackground
    mov bp, Man
    call DrawMan

    ; The second step of the secret, the B, with the man at one place.
    es
    cmp byte [Letter1], 0
    je Done
    push dx
    mov ah, 3
    mov bh, 0
    int $10
    mov ax, dx
    pop dx
    push ax
    cmp dx, $240F
    jne PutCursorBack
    mov dx, $0C0F
    mov ah, 2
    mov bh, 0
    int $10
    mov al, 'B'
    es
    mov byte [AllDone], 0
    call PrintOnBoth
    es
    mov byte [AllDone], 1
    es
    mov byte [Letter2], 1
    PutCursorBack:
    pop ax
    push dx
    mov dx, ax
    mov ah, 2
    mov bh, 0
    int $10
    pop dx
    Done:
    ret
    Blocked:
    mov bx, 64
    mov cx, 32
    call MakeSound
    ret
.endproc

;; Moves the man down.
;; In: CX = the rows, DX = his row and column, less a row
;; Out: DX = his row and column, CX = 0
.proc WalkDown
    push cx
    inc dh
    call SaveBackground
    mov bp, Man
    call DrawMan
    call RestoreBackground
    pop cx
    loop WalkDown
    call SaveBackground
    mov bp, Man
    call DrawMan
    ret
.endproc

;; Sounds the speaker.
;; In: BX = the length, in waves, CX = the length of half a wave
.proc MakeSound
    in al, BoardControl
    push ax
    NextWave:
    and al, $FC
    out BoardControl, al
    push cx
    FirstHalf:
    loop FirstHalf
    or al, 2
    out BoardControl, al
    pop cx
    push cx
    SecondHalf:
    loop SecondHalf
    dec bx
    pop cx
    jne NextWave
    pop ax
    out BoardControl, al
    ret
.endproc

;; Writes a character at the cursor on both pictures, as <WriteTerminal> does, and puts the cursor back.
;; In: AL = the character, DX = the cursor's place
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc PrintOnBoth
    push bx
    push cx
    push dx
    push ax
    mov ah, 14
    es
    mov bl, [TextColor]
    mov bh, 0
    int $10
    mov ah, 2
    mov bh, 0
    int $10
    call SwapPictures
    pop ax
    mov ah, 14
    es
    mov bl, [TextColor]
    mov bh, 0
    int $10

    ; When all of the keys are done the pictures stay as they are after the first of them.
    es
    cmp byte [AllDone], 0
    jne Done
    call SwapPictures
    Done:
    pop dx
    pop cx
    pop bx
    ret
.endproc

;; Clears both pictures, and starts with the man at the upper left.
;; Out: DX = $0101
.proc ClearPictures
    mov bl, 2
    mov bh, 3
    mov al, $83
    mov ah, 5
    int $10
    call ClearPicture
    mov bl, 3
    mov bh, 2
    mov al, $83
    mov ah, 5
    int $10
    call ClearPicture
    mov dx, $0101
    call SaveBackground
    call SwapPictures
    call SaveBackground
    call SwapPictures
    ret
.endproc

;; Clears the 16K that the CPU sees.
;; Keeps: BX, DX, SI, BP, ES
.proc ClearPicture
    push es
    mov dx, COLOR_MEMORY
    mov es, dx
    xor di, di
    mov cx, $2000
    xor ax, ax
    rep
    stosw
    pop es
    ret
.endproc

;; Makes the five pictures of the man from the ROM's three: each row gets 16 dots more, and the ones to the left are
;; mirrored.
.proc BuildMen
    mov di, Man
    mov cx, $0640                       ; all of them, and as much again
    xor ax, ax
    rep
    stosw
    mov si, ManPictures-ROM_BASE
    mov di, Man+2
    mov cx, 96
    NextRow:
    push cx
    mov cx, 6
    rep
    movsb
    pop cx
    add di, 4
    loop NextRow
    mov si, ManPictures+192-ROM_BASE
    mov di, ManLeft1+7
    mov cx, 64
    NextMirrored:
    push cx
    mov cx, 6

    ; The four dots in a byte change places, and the bytes go from the row's end.
    NextByte:
    mov al, [si]
    ror al, 1
    ror al, 1
    ror al, 1
    ror al, 1
    mov ah, al
    shl al, 1
    shl al, 1
    and al, $CC
    shr ah, 1
    shr ah, 1
    and ah, $33
    or al, ah
    es
    mov [di], al
    dec di
    inc si
    loop NextByte
    pop cx
    add di, 16
    loop NextMirrored
    ret
.endproc

;; Characters 128 to 132 while the first picture shows: a line above, a line at the left, both, their corner, and the
;; piece.
AdventureFont:
    ; 128, a line above
    ROW "########"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    ; 129, a line at the left
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"

    ; 130, both
    ROW "########"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"
    ROW "##......"

    ; 131, the lines' corner
    ROW "##......"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"
    ROW "........"

    ; 132, the piece
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "....####"
    ROW "########"
    ROW "########"

;; Where the box's lines above and below are, and how long: the column and the row, and then the length.
BoxLines:
    .word $080C, 19
    .word $100C, 19

;; The same for the box's sides.
BoxSides:
    .word $090C, 7
    .word $081F, 8
    .res 10

;; Keeps what is at a place of the picture that is being drawn, 40 by 32 dots.
;; In: DX = the row and the column
;; Keeps: DX, DS, ES
.proc SaveBackground
    push dx
    es
    cmp byte [DrawingPicture], 0
    je InFirst
    mov bx, Behind2
    es
    mov [Behind2Place], dx
    jmps HaveBuffer
    InFirst:
    es
    mov [Behind1Place], dx
    mov bx, Behind1
    HaveBuffer:
    mov ax, 0
    mov al, dh
    mul byte [BytesInRow-ROM_BASE]
    shl dl, 1
    mov dh, 0
    add ax, dx
    mov bp, ax
    mov si, 0
    mov di, $0200
    push ds
    push es
    mov ax, COLOR_MEMORY
    mov ds, ax
    mov ax, 0
    call CopyBlock
    pop es
    pop ds
    pop dx
    ret
.endproc

;; Puts back what was where the man is in the picture that is being drawn.
;; Keeps: DX, DS, ES
.proc RestoreBackground
    push dx
    es
    cmp byte [DrawingPicture], 0
    je InFirst
    mov bp, Behind2
    es
    mov dx, [Behind2Place]
    jmps HaveBuffer
    InFirst:
    es
    mov dx, [Behind1Place]
    mov bp, Behind1
    HaveBuffer:
    mov ax, 0
    mov al, dh
    mul byte [BytesInRow-ROM_BASE]
    shl dl, 1
    mov dh, 0
    add ax, dx
    mov bx, ax
    mov di, 0
    mov si, $0200
    push ds
    push es
    push es
    pop ds
    mov ax, COLOR_MEMORY
    mov es, ax
    mov ax, 0
    call CopyBlock
    pop es
    pop ds
    pop dx
    ret
.endproc

;; Draws the man in the picture that is being drawn, and shows it.
;; In: DX = the row and the column, ES:BP = the man, which is one of <Man> and those after it
;; Keeps: DX, DS, ES
.proc DrawMan
    push dx
    push ds
    mov ax, cs
    mov ds, ax
    mov ax, 0
    mov al, dh
    mul byte [BytesInRow-ROM_BASE]
    shl dl, 1
    mov dh, 0
    add ax, dx
    mov bx, ax
    pop ds
    mov si, $0200
    mov di, 0
    push ds
    push es
    mov ax, COLOR_MEMORY
    mov es, ax
    mov ax, ADVENTURE_DATA
    mov ds, ax
    mov ax, 1
    call CopyBlock
    pop es
    pop ds
    pop dx
    call SwapPictures
    ret
.endproc

;; Shows the picture that was being drawn, and lets the CPU draw in the other.
;; Keeps: CX, DX, SI, DI, BP, DS, ES
.proc SwapPictures
    es
    cmp byte [DrawingPicture], 1
    je ShowFirst
    es
    mov byte [DrawingPicture], 1
    mov bl, 2
    mov bh, 3
    jmps Show
    ShowFirst:
    es
    mov byte [DrawingPicture], 0
    mov bl, 3
    mov bh, 2
    Show:
    mov al, $83
    mov ah, 5
    int $10
    ret
.endproc

;; Copies 40 by 32 dots. In the display's memory the odd lines are 8K after the even ones.
;; In: DS:BP = the source, ES:BX = the destination, SI = $0200 when the destination is the display, else 0, DI = $0200
;; when the source is, else 0, AX = 1 to combine them by an or, else 0
.proc CopyBlock
    mov dx, $0010
    NextPair:
    mov cx, 5
    push ax
    NextWord:
    pop ax
    cmp ax, 1
    je Combine
    push ax
    ds
    mov ax, [bp+0]
    es
    mov [bx], ax
    jmps AfterWord
    nop
    Combine:
    push ax
    ds
    mov ax, [bp+0]
    es
    or ax, [bx]
    es
    mov [bx], ax
    AfterWord:
    add bx, 2
    add bp, 2
    loop NextWord
    mov cx, 5
    cmp si, 0
    jne BackInDisplay
    sub bp, 10
    jmps OddLine
    BackInDisplay:
    sub bx, 10
    OddLine:
    mov ax, es
    add ax, si
    mov es, ax
    mov ax, ds
    add ax, di
    mov ds, ax
    NextOddWord:
    pop ax
    cmp ax, 1
    je CombineOdd
    push ax
    ds
    mov ax, [bp+0]
    es
    mov [bx], ax
    jmps AfterOddWord
    nop
    CombineOdd:
    push ax
    ds
    mov ax, [bp+0]
    es
    or ax, [bx]
    es
    mov [bx], ax
    AfterOddWord:
    add bx, 2
    add bp, 2
    loop NextOddWord
    dec dx
    cmp si, 0
    jne NextDisplayLine
    add bp, 70
    jmps HaveLine
    NextDisplayLine:
    add bx, 70
    HaveLine:
    mov ax, es
    sub ax, si
    mov es, ax
    mov ax, ds
    sub ax, di
    mov ds, ax
    pop ax
    cmp dx, 0
    je Done
    jmp NextPair
    Done:
    ret
.endproc

;; The bytes in a row of the picture, which is four lines. The word here is right too, as the byte after it is 0.
BytesInRow:
    .byte $A0

;; One line of the man.
;; Parameters: dots = its 24 dots: 1 to 3 for a color, which is green, red or brown in the first picture, and . for the
;; background
.macro MAN_ROW dots
    .assert .strlen(dots) = 24, "A MAN_ROW has 24 dots."
    .repeat 6, part
        RowBits: .set 0
        .repeat 4, dot
            RowBits: .set (RowBits << 2) | (.strat(dots, part*4 + dot) - '0') * (.strat(dots, part*4 + dot) != '.')
        .endrepeat
        .byte RowBits
    .endrepeat
.endmacro

;; The man from the front, and two steps to the right: 24 by 32 dots each, with 2 bits for a dot.
ManPictures:
    ; From the front
    MAN_ROW "......222222222222......"
    MAN_ROW "......222222222222......"
    MAN_ROW "....2222222222222222...."
    MAN_ROW "......333333333333......"
    MAN_ROW ".....33333333333333....."
    MAN_ROW "....3333322333223333...."
    MAN_ROW "....3333333333333333...."
    MAN_ROW ".....33333333333333....."
    MAN_ROW ".....33332333323333....."
    MAN_ROW "......333322223333......"
    MAN_ROW ".......3333333333......."
    MAN_ROW "........33333333........"
    MAN_ROW "..........3333.........."
    MAN_ROW "....1111222222221111...."
    MAN_ROW "..11111111111111111111.."
    MAN_ROW ".1111111111111111111111."
    MAN_ROW "111.1111111111111111.111"
    MAN_ROW "1111..111111111111..1111"
    MAN_ROW "..11111111111111111111.."
    MAN_ROW ".....13311111111331....."
    MAN_ROW "......332222222233......"
    MAN_ROW "......222222222222......"
    MAN_ROW "......222222222222......"
    MAN_ROW "......222222222222......"
    MAN_ROW "......222222222222......"
    MAN_ROW "......222222222222......"
    MAN_ROW ".....22222222222222....."
    MAN_ROW ".....222222..222222....."
    MAN_ROW ".....222222..222222....."
    MAN_ROW ".....222222..222222....."
    MAN_ROW "...3333333....3333333..."
    MAN_ROW "...3333333....3333333..."

    ; His first step to the right
    MAN_ROW "...........2222222222..."
    MAN_ROW "...........2222222222..."
    MAN_ROW "........2222222222222222"
    MAN_ROW "...........3333333333..."
    MAN_ROW "..........333333333333.."
    MAN_ROW "..........333333332233.."
    MAN_ROW "..........3333333333333."
    MAN_ROW "..........3333333333333."
    MAN_ROW "..........333333332233.."
    MAN_ROW "...........33333333322.."
    MAN_ROW "............33333333...."
    MAN_ROW "..............3333......"
    MAN_ROW "..............3333......"
    MAN_ROW "..............2222......"
    MAN_ROW "............111111......"
    MAN_ROW "...........11111111....."
    MAN_ROW "..........111111111....."
    MAN_ROW ".........11111111111...."
    MAN_ROW "........111.11111111...."
    MAN_ROW ".........11111111111...."
    MAN_ROW "..........1111222222...."
    MAN_ROW "............33322222...."
    MAN_ROW "............33322222...."
    MAN_ROW "............22222222...."
    MAN_ROW "............22222222...."
    MAN_ROW "............2222.2222..."
    MAN_ROW "............2222..2222.."
    MAN_ROW "............2222...2222."
    MAN_ROW "............2222..2222.."
    MAN_ROW "............2222.2222..."
    MAN_ROW "............3333.333...."
    MAN_ROW "............33333.3333.."

    ; His second step to the right
    MAN_ROW ".......2222222222......."
    MAN_ROW ".......2222222222......."
    MAN_ROW "....2222222222222222...."
    MAN_ROW ".......3333333333......."
    MAN_ROW "......333333333333......"
    MAN_ROW "......333333332233......"
    MAN_ROW "......3333333333333....."
    MAN_ROW "......3333333333333....."
    MAN_ROW "......333333333233......"
    MAN_ROW ".......33333333322......"
    MAN_ROW "........33333333........"
    MAN_ROW "..........3333.........."
    MAN_ROW "..........3333.........."
    MAN_ROW "..........2222.........."
    MAN_ROW "........11111111.....333"
    MAN_ROW "......1111111111.....333"
    MAN_ROW ".....111111111111...111."
    MAN_ROW "....11111111111111.111.."
    MAN_ROW "...1111.1111111111111..."
    MAN_ROW "...111..11111111.111...."
    MAN_ROW "...333..22222222........"
    MAN_ROW "...333..22222222........"
    MAN_ROW "........22222222........"
    MAN_ROW "........22222222........"
    MAN_ROW "........2222222222222..."
    MAN_ROW "........2222222222222..."
    MAN_ROW "........2222222222222..."
    MAN_ROW "..33222222........222..."
    MAN_ROW "..33222222........222..."
    MAN_ROW "..33222222........222..."
    MAN_ROW "..33..............3333.."
    MAN_ROW "..................3333.."

    .res 12