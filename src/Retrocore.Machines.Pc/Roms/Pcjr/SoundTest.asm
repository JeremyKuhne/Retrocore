; retrocore: style=strict

;; The test of the sound: 9 in the menu.

;; Interrupt $8A: tests the sound chip and the speaker.
;; In: AH = 0 or 1 to show the picture, or '9' for the test
;; Out: carry = set for a test, with DH = 0, or DX = $3F20 and BX = $FFFF after Fn and Break
.proc TestSound
    cmp ah, 0
    je ShowPicture
    cmp ah, 1
    je ShowPicture
    cmp ah, '9'
    je Test
    jmp Return
    ShowPicture:
    mov al, 10
    mov bp, SoundPicture-ROM_BASE
    int $81
    int $82
    clc
    jmp Return

    ; A beep of the timer's comes first, and then the sound chip has the speaker.
    Test:
    mov ah, 1
    call TestBeep
    mov cx, 15
    call Delay
    in al, BoardControl
    push ax
    or al, $70
    out BoardControl, al
    mov al, $9F
    NextVoice:
    out SoundChip, al
    add al, $20
    jae NextVoice

    ; Each of the three tones rises, and then fades.
    mov bx, $84E0
    mov dx, $0308
    mov bp, SoundPicture-ROM_BASE
    NextTone:
    or dl, $80
    int $82
    call StopAsked
    jb Finish
    mov cx, 511
    call PlaySweep
    mov cx, 4
    call Delay
    mov cx, $CFFF
    xor bx, $94EF
    call PlaySweep
    xor bx, $94EF
    add bh, 32
    cmp bh, $E4
    jne NextTone
    mov dx, $0C8C
    int $82
    call StopAsked
    jb Finish

    ; A noise rises with the third tone, and fades. A white noise follows.
    mov cx, 511
    mov bx, $C0E0
    mov al, $E3
    out SoundChip, al
    mov al, $F0
    out SoundChip, al
    call PlaySweep
    mov cx, 4
    call Delay
    mov bx, $700F
    call PlaySweep
    or dl, $80
    int $82
    call StopAsked
    jb Finish
    mov al, $E5
    out SoundChip, al
    mov al, $F0
    out SoundChip, al
    mov cx, 20
    call Delay
    mov al, $FF
    out SoundChip, al
    mov cx, 6
    call Delay
    mov dh, 0
    Finish:
    pop ax
    out BoardControl, al
    stc
    retf 2
    Return:
    iret
.endproc

;; Raises a tone from the lowest pitch, or lets a voice fade from its loudest.
;; In: BX = the last value: bits 12 to 15 are the register, 8, $0A or $0C for a tone, or an attenuator's less 8. Bits 0
;; to 3 are the value's low bits, bits 4 to 9 a tone's other six, and bit 10 is 1 to turn the voice to its loudest
;; first. CX = how long a step lasts
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.proc PlaySweep
    push dx
    push bx
    push cx
    mov cl, 4
    ror bx, cl
    ror bh, cl
    mov al, bh
    jb LowestPitch
    and al, $F0
    mov dl, 1
    or al, $80
    mov ah, 0
    jmps Start
    nop
    LowestPitch:
    or al, $0F
    mov dl, $FF
    mov ah, 63
    Start:
    out SoundChip, al
    mov dh, al
    or bh, $80
    test al, $10
    jne HaveStart
    mov al, ah
    out SoundChip, al
    test bl, $40
    je NextCoarse
    mov al, bh
    and al, $F0
    add al, $10
    out SoundChip, al
    HaveStart:
    and bl, $BF
    NextCoarse:
    mov al, dh
    Next:
    out SoundChip, al
    cmp al, bh
    jne Step
    cmp ah, bl
    je Done
    Step:
    pop cx
    push cx
    Wait:
    loop Wait
    add al, dl
    mov cl, al
    mov ch, dh
    and cx, $F0F0
    cmp ch, cl
    je Next
    test bh, $10
    jne Done
    add ah, dl
    mov al, ah
    out SoundChip, al
    jmps NextCoarse
    Done:
    pop cx
    pop bx
    pop dx
    ret
.endproc

;; A speaker in the menu, for <ShowText>, with the test's digit.
SoundPicture:
    .byte 30
    .byte 10, 10, 11, 3, '/', 179, ' ', 14, 11, 250, 201, 205, ' ', 179
    .byte 11, 252, 200, 205, ' ', 179, 14, 11, 253, '\', 179, 10, 11, 254
    .byte 12
    .byte 255
    .byte 3
    .byte 135, '9'
    .byte 162, 253, 31, 126, 252
