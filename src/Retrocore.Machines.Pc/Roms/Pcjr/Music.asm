; retrocore: style=strict

;; The Keyboard Adventure's tunes, and what plays them.

;; Starts a tune, which goes on by the timer's ticks. If one is playing, it does nothing.
;; In: BX = the tune, in the caller's data segment
;; Out: DS = CS, if it starts the tune
;; Keeps: AX, BX, CX, DX, SI, DI, BP, ES
.proc PlayTune
    push es
    push ax
    push bx
    push ds
    mov ax, cs
    mov ds, ax
    mov ax, MUSIC_DATA
    mov es, ax
    WaitForStop:
    es
    mov al, [MusicState]
    test al, 2
    jne WaitForStop
    test al, 1
    jne Done
    es
    mov byte [MusicState], 1
    mov al, $9F                         ; each of the four attenuators to silence
    NextVoice:
    out SoundChip, al
    add al, 32
    jae NextVoice
    in al, BoardControl
    es
    mov [OldBoardControl], al
    or al, $70                          ; the speaker has the sound chip
    out BoardControl, al
    pop ax
    es
    mov [TuneSegment], ax
    es
    mov [NextNote], bx
    sub bx, 2                           ; the pieces that follow are before the tune
    es
    mov [NextPiece], bx
    es
    mov byte [NoteTicks], 1
    mov bx, MusicTick-ROM_BASE
    push ds
    xor ax, ax
    mov ds, ax
    mov ax, [TickVector]
    es
    mov [OldTickVector], ax
    mov ax, [TickVector+2]
    es
    mov [OldTickSegment], ax
    cli
    mov [TickVector], bx
    push cs
    pop ax
    mov [TickVector+2], ax
    pop ds
    sti
    push ds
    Done:
    pop ds
    pop bx
    pop ax
    pop es
    ret
.endproc

;; Interrupt $1C while a tune plays: counts the note's ticks, and plays the next. The interrupt that was there comes
;; after it. A tune is made of these bytes:
;;
;; - A note: bits 6 and 7 are the voice, and 0 to 5 the pitch, in half tones from 1, the A of 110 Hz, or 0 for silence.
;;   A byte after it with all of bits 2 to 5 set and the same voice is its loudness in bits 0 and 1: 0 is the loudest,
;;   and without one it is between 1 and 2.
;; - 1 to 56: how many ticks the notes before it last.
;; - 58, and the ticks: the next piece begins then. The words before the tune are the addresses of its pieces, the last
;;   one first.
;; - 57 or 59: the end.
;;
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.proc MusicTick
    push ax
    push bx
    push cx
    push dx
    push di
    push si
    push bp
    push ds
    push es
    mov ax, cs
    mov ds, ax
    mov ax, MUSIC_DATA
    mov es, ax
    es
    mov al, [MusicState]
    test al, 1
    jne CountTicks
    jmp End
    CountTicks:
    es
    dec byte [NoteTicks]
    je NextNotes
    jmp CallOld
    NextNotes:
    es
    mov ax, [TuneSegment]
    es
    mov si, [NextNote]
    es
    mov di, [NextPiece]
    mov ds, ax
    cld
    lodsb
    DoNote:
    xor dx, dx
    xor cx, cx
    mov bl, al
    mov bh, bl
    mov cl, bl
    shr bx, 1
    and bh, $E0
    or bx, $809F
    and cl, $3F
    jne Sounds

    ; BL = the voice's attenuator, at silence, and BH = its pitch.
    mov al, bl
    out SoundChip, al
    lodsb
    mov dl, al
    jmps CheckNext
    Sounds:
    dec cx
    push cx
    shr cl, 1
    mov bp, PitchLows-ROM_BASE
    push di
    mov di, cx
    cs
    mov ah, [bp+di]
    pop di
    jae HighHalf
    and ah, $0F
    jmps HavePitch
    HighHalf:
    mov cl, 4
    shr ah, cl
    HavePitch:
    pop cx
    or ah, bh
    mov al, bl
    out SoundChip, al
    mov al, ah
    out SoundChip, al
    mov bp, PitchHighs-ROM_BASE
    push di
    mov di, cx
    cs
    mov al, [bp+di]
    pop di
    out SoundChip, al
    or bh, $12
    lodsb
    mov dl, al
    shr al, 1
    or al, $81                          ; is it this voice's loudness?
    cmp al, bl
    mov al, bh
    jne SetLoudness
    and al, $F0
    and dl, 3
    cmp dl, 2
    jl HaveLoudness
    inc dx                              ; 0, 1, 3 and 4 are 0, 2, 6 and 8 decibels less
    HaveLoudness:
    or al, dl
    out SoundChip, al
    lodsb
    mov dl, al
    jmps CheckNext
    SetLoudness:
    out SoundChip, al

    ; A note for another voice belongs to the same time.
    CheckNext:
    mov al, dl
    cmp dx, 59
    jl CheckTicks
    je End
    jmp DoNote
    CheckTicks:
    cmp dl, 57
    jg BeginPiece
    je End
    jmps KeepPlace
    End:
    mov al, $9F
    NextVoice:
    out SoundChip, al
    add al, 32
    jae NextVoice
    mov ax, MUSIC_DATA
    mov es, ax
    push ds
    xor ax, ax
    mov ds, ax
    es
    mov al, [OldBoardControl]           ; the speaker as it was
    out BoardControl, al
    cli
    es
    mov ax, [OldTickVector]
    mov [TickVector], ax
    es
    mov ax, [OldTickSegment]
    mov [TickVector+2], ax
    sti
    pop ds
    es
    mov byte [MusicState], 0
    jmps CallOld
    BeginPiece:
    lodsb
    mov si, [di]
    dec di
    dec di
    KeepPlace:
    push ax
    mov ax, MUSIC_DATA
    mov es, ax
    pop ax
    es
    mov [NoteTicks], al
    es
    mov [NextNote], si
    es
    mov [NextPiece], di
    CallOld:
    pushf
    es
    callf [OldTickVector]
    pop es
    pop ds
    pop bp
    pop si
    pop di
    pop dx
    pop cx
    pop bx
    pop ax
    iret
.endproc

;; The low four bits of each pitch's divisor, two to a byte, the first in bits 4 to 7.
PitchLows:
    .byte $BF, $97, $7A, $F7, $0C, $BA, $C0, $5B
    .byte $3D, $73, $0E, $DD, $E0, $26, $AE, $4A
    .byte $07, $F7, $F8, $1B, $5F, $A5, $0C, $73
    .byte $0C, $95, $20, $DA, $86, $42, $0E, $C0

;; The high six bits of each pitch's divisor.
PitchHighs:
    .byte $3F, $3B, $38, $35, $32, $2F, $2C, $2A
    .byte $28, $25, $23, $21, $1F, $1E, $1C, $1A
    .byte $19, $17, $16, $15, $14, $12, $11, $10
    .byte $0F, $0F, $0E, $0D, $0C, $0B, $0B, $0A
    .byte $0A, $09, $08, $08, $07, $07, $07, $06
    .byte $06, $05, $05, $05, $05, $04, $04, $04
    .byte $04, $03, $03, $03, $03, $03, $02, $02
    .byte $02, $02, $02, $02, $02, $01, $01

;; The rest of <FirstTune>: three times the same again, and then the end.
FirstTunePieces:
    .word RestAndEnd-ROM_BASE, FirstTune-ROM_BASE, FirstTune-ROM_BASE, FirstTune-ROM_BASE

;; The tune of F1, and of the falls.
FirstTune:
    .byte $17, $52, $8B, $04, $4F, $86, $04, $19, $4D, $86, $02, $1C, $02, $1B, $50, $8A
    .byte $02, $19, $02, $1E, $4F, $8B, $04, $17, $5E, $8F, $04, $1E, $4F, $8B, $02, $20
    .byte $02, $1B, $52, $8B, $02, $1C, $02, $19, $56, $86, $04, $16, $46, $86, $04, $19
    .byte $50, $8A, $02, $1C, $02, $1B, $4A, $90, $02, $19, $02, $17, $4F, $8B, $02, $23
    .byte $5B, $02, $22, $59, $8B, $02, $20, $57, $02, $1E, $56, $86, $02, $1C, $54, $02
    .byte $1B, $52, $86, $02, $19, $50, $02, $17, $4F, $8B, $04, $86, $04, $19, $4D, $86
    .byte $02, $1C, $02, $1B, $50, $8A, $02, $19, $02, $1E, $4F, $8B, $04, $17, $5E, $8F
    .byte $04, $1E, $4F, $8B, $02, $20, $02, $1B, $52, $86, $02, $1C, $02, $19, $56, $86
    .byte $04, $16, $46, $86, $04, $19, $50, $8A, $02, $1C, $02, $1B, $4A, $8A, $02, $19
    .byte $02, $17, $4F, $8B, $02, $1E, $5B, $02, $19, $56, $86, $02, $1B, $50, $02, $17
    .byte $4F, $8B, $04, $0F, $4B, $8B, $04, $00, $40, $80, $C0, $3A, $01

;; Silence, and the end.
RestAndEnd:
    .byte $00, $3B

;; What follows <RiseTune>.
RisePiece:
    .word EndOfRise-ROM_BASE

;; A scale up, for the man's way back to the top.
RiseTune:
    .byte $09, $01, $0D, $01, $0B, $01, $0F, $01, $0D, $01, $10, $01, $0F, $01, $12, $01
    .byte $10, $01, $14, $01, $12, $01, $15, $01, $14, $01, $17, $01, $15, $01, $19, $01
    .byte $17, $01, $1B, $01, $19, $01, $1C, $01, $1B, $01, $1E, $01, $1C, $01, $20, $01
    .byte $1E, $01, $21, $01, $20, $01, $23, $01, $21, $01, $25, $01, $23, $01, $27, $01
    .byte $00, $40, $80, $C0, $3A, $01

;; Silence, and the end.
EndOfRise:
    .byte $00, $3B

;; What follows <DropTune>.
DropPiece:
    .word EndOfDrop-ROM_BASE

;; A scale down, for the man's way to a key.
DropTune:
    .byte $28, $01, $23, $01, $27, $01, $21, $01, $25, $01, $20, $01, $23, $01, $1E, $01
    .byte $21, $01, $1C, $01, $20, $01, $1B, $01, $1E, $01, $19, $01, $1C, $01, $17, $01
    .byte $1B, $01, $15, $01, $19, $01, $14, $01, $17, $01, $12, $01, $15, $01, $10, $01
    .byte $14, $01, $0F, $01, $12, $01, $0D, $01, $10, $01, $0B, $01, $0F, $01, $09, $01
    .byte $00, $40, $80, $C0, $3A, $01

;; Silence, and the end.
EndOfDrop:
    .byte $00, $3B

;; The rest of <SecondTune>: the same once more, and then the end.
SecondTunePieces:
    .word EndOfSecondTune-ROM_BASE, SecondTune-ROM_BASE

;; The tune of F2.
SecondTune:
    .byte $00, $40, $80, $04, $23, $4B, $97, $04, $17, $63, $8B, $04, $0B, $57, $A3, $04
    .byte $1F, $53, $87, $10, $00, $40, $80, $04, $21, $49, $95, $04, $15, $61, $89, $04
    .byte $09, $55, $A1, $04, $1E, $52, $86, $10, $1E, $52, $86, $10, $00, $40, $80, $04
    .byte $17, $04, $00, $57, $04, $17, $40, $04, $00, $50, $93, $04, $18, $04, $00, $58
    .byte $04, $18, $40, $04, $00, $53, $97, $04, $1F, $04, $00, $5F, $04, $1F, $40, $04
    .byte $17, $5C, $80, $10, $00, $5C, $80, $04, $17, $04, $00, $57, $04, $17, $40, $04
    .byte $00, $4B, $92, $04, $18, $04, $00, $58, $04, $18, $40, $04, $00, $4F, $97, $04
    .byte $21, $4F, $04, $00, $61, $04, $21, $40, $04, $1E, $5B, $86, $10, $1E, $5B, $86
    .byte $04, $23, $80, $04, $00, $04, $21, $04, $00, $5F, $80, $04, $13, $04, $00, $93
    .byte $04, $15, $80, $04, $1E, $57, $80, $04, $23, $04, $00, $A3, $04, $21, $80, $04
    .byte $00, $57, $9F, $04, $13, $40, $04, $00, $53, $04, $15, $40, $04, $1E, $57, $80
    .byte $04, $23, $04, $00, $63, $04, $21, $40, $04, $1F, $57, $90, $08, $00, $40, $80
    .byte $08, $1C, $56, $8C, $08, $00, $40, $80, $08, $23, $5B, $8B, $08, $00, $40, $80
    .byte $08, $00, $40, $80, $C0, $3A, $01

;; Silence, and the end.
EndOfSecondTune:
    .byte $00, $3B
    .res $F3FFF-*

;; Makes the sum of these 8K 0.
AdventureChecksum:
    .byte $77
