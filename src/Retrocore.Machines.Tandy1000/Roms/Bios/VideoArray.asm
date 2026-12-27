; retrocore: style=strict

;; The 1000 SX's tables for a color adapter, and what sets the board's video array up. In the first 1000
;; <SetUpVideoArray> comes after <SetMode>, and the rest after <SetPalette>.

;; What a programmer left here.
Initials:
    .byte "by LSD"
.if VERSION = 1
    .res $FE6F2-*
.endif

.if VERSION = 2

;; The values of the 6845's registers 0 to 15 like <ModeTable>, for a color adapter on the bus, whose characters have
;; eight lines. No mode uses the last 16.
CardModeTable:

    ; 40 columns.
    .byte $38, $28, $2D, $0A, $1F, $06, $19, $1C, $02, $07, $06, $07, $00, $00, $00, $00

    ; 80 columns.
    .byte $71, $50, $5A, $0A, $1F, $06, $19, $1C, $02, $07, $06, $07, $00, $00, $00, $00

    ; Graphics.
    .byte $38, $28, $2D, $0A, $7F, $06, $64, $70, $02, $01, $06, $07, $00, $00, $00, $00

    ; The monochrome display.
    .byte $61, $50, $52, $0F, $19, $06, $19, $19, $02, $0D, $0B, $0C, $00, $00, $00, $00
    .byte $71, $50, $5A, $0E, $3F, $06, $32, $38, $02, $03, $06, $07, $00, $00, $00, $00

;; Sets the board's video array up for a mode: the palette, the border and the kind of colors.
;; In: DisplayMode = the mode
;; Keeps: BP, DI
.proc SetUpVideoArray
    ; Color 0 to 15 is itself.
    mov bl, PALETTE
    mov cx, 16
    mov dx, VideoArray
    xor ah, ah
    NextColor:
    mov al, bl
    out dx, al
    add dx, 4
    mov al, ah
    out dx, al
    inc bl
    inc ah
    sub dx, 4
    loop NextColor

    ; Mode 10 has four colors: 0, 3, 5 and 15.
    cmp byte [DisplayMode], 10
    jne SetArrayMode
    mov al, PALETTE+1
    out dx, al
    mov al, 3
    add dx, 4
    out dx, al
    sub dx, 4
    mov al, PALETTE+2
    out dx, al
    mov al, 5
    add dx, 4
    out dx, al
    sub dx, 4
    mov al, PALETTE+3
    out dx, al
    mov al, 15
    add dx, 4
    out dx, al
    sub dx, 4

    ; All bits of a color count, and the border is black.
    SetArrayMode:
    mov al, PALETTE_MASK
    out dx, al
    add dx, 4
    mov al, $0F
    out dx, al
    sub dx, 4
    mov al, BORDER_COLOR
    out dx, al
    add dx, 4
    xor al, al
    out dx, al
    sub dx, 4

    ; <ARRAY_MODE> is 0 in modes 0 to 6, 4 in mode 7, $14 in modes 8 and 9, and $0C in mode 10.
    mov al, ARRAY_MODE
    out dx, al
    add dx, 4
    mov al, 0
    cmp byte [DisplayMode], 6
    jle MaybeMode9
    mov al, 4
    cmp byte [DisplayMode], 8
    jne MaybeMode9
    mov al, $14
    jmps PutArrayMode
    MaybeMode9:
    cmp byte [DisplayMode], 9
    jne MaybeMode10
    mov al, $14
    jmps PutArrayMode
    MaybeMode10:
    cmp byte [DisplayMode], 10
    jne PutArrayMode
    mov al, $0C
    PutArrayMode:
    out dx, al

    ; F1 at the start: a palette of grays.
    cmp byte [GrayPalette], $FF
    jne Done
    mov ah, PALETTE
    mov si, GrayColors-ROM_BASE
    mov cx, 16
    nop
    mov dx, VideoArray
    NextGray:
    mov al, ah
    out dx, al
    add dx, 4
    cs
    mov al, [si]
    out dx, al
    sub dx, 4
    inc si
    inc ah
    loop NextGray

    ; The picture is right only with a register below $10 chosen.
    Done:
    mov dx, VideoArray
    xor al, al
    out dx, al
    ret
.endproc

;; Changes a color of the palette, at the next vertical retrace.
;; In: BL = the color to change, 0 to 15, BH = the color to show instead
;; Out: carry = set when BL is above 15
;; Keeps: BX, CX
.proc SetPaletteRegister
    mov dx, VideoArray
    mov al, bl
    cmp al, PALETTE
    jae BadColor
    push ax
    push dx
    mov dx, VideoArray
    WaitForPicture:
    in al, dx
    test al, 8
    jne WaitForPicture
    cli
    WaitForRetrace:
    in al, dx
    test al, 8
    je WaitForRetrace
    pop dx
    pop ax
    add al, PALETTE
    out dx, al
    add dx, 4
    mov al, bh
    out dx, al
    sti
    clc
    ret
    BadColor:
    stc
    ret
.endproc

;; Writes a pair of the 6845's registers.
;; In: BH = the first one's number, BL = the other's, CH = the value for the first one, CL = the one for the other
;; Keeps: AH, BX, CX
.proc WriteCrtc
    mov dx, [CrtcPort]
    mov al, bh
    out dx, al
    inc dx
    mov al, ch
    out dx, al
    dec dx
    mov al, bl
    out dx, al
    inc dx
    mov al, cl
    out dx, al
    ret
.endproc

;; Finds a dot for <ReadDot> and <WriteDot>.
;; In: CX = the column, DX = the line
;; Out: ES:BX = its byte, CL = how many bits are to the right of the dot in its byte, AH = the bits of a dot, at the
;;     byte's right, but only two of the four in modes 8 and 9, DL = the same, DH = the other bits, carry = set when
;;     there is no such dot
;; Keeps: AL
.proc FindDot
    push ax
    mov ax, MONOCHROME_MEMORY
    mov es, ax
    pop ax
    cmp dx, $00C7
    ja NoDot
    mov ah, [DisplayMode]
    cmp ah, 4
    je Columns320
    cmp ah, 5
    je Columns320
    cmp ah, 6
    je OneBit
    cmp ah, 8
    je Mode8
    cmp ah, 9
    je Columns320
    cmp ah, 10
    je OneBit
    NoDot:
    stc
    jmps Return
    Mode8:
    cmp cx, $009F
    ja NoDot
    jmps TwoBits
    Columns320:
    cmp cx, $013F
    ja NoDot
    TwoBits:
    call FindDotPlace
    mov ah, 3
    mov dx, $FC03
    jmps Found
    OneBit:
    cmp cx, $027F
    ja NoDot
    call FindDotPlace
    mov ah, 1
    mov dx, $FE01
    Found:
    clc
    Return:
    ret
.endproc

;; The palette for a monochrome monitor: 7 for the dark colors from 1 on, and 15 for the bright ones from 9 on.
GrayColors:
    .byte $00, $07, $07, $07, $07, $07, $07, $07, $08, $0F, $0F, $0F, $0F, $0F, $0F, $0F
    .res $FE6F2-*, $FF
.endif
