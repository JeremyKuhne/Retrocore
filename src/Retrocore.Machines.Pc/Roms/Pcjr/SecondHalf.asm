; retrocore: style=strict

;; The start of the ROM's second half: Cassette BASIC's vector, the keyboard's sounds, and the shapes of characters 128
;; to 255.

;; IBM's part number and copyright, for the ROM's second half.
Copyright2:
    .byte "1504037 COPR. IBM 1981,1983"

;; Sets interrupt 9 to <KeyboardInterrupt>.
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: REAL_VECTOR_SETUP (JRTR83)
.proc SetKeyboardVector
    push ax
    push bx
    push es
    xor ax, ax
    mov es, ax
    mov bx, $9*$4
    es
    mov word [bx], KeyboardInterrupt-ROM_BASE
    inc bx
    inc bx
    push cs
    pop ax
    es
    mov [bx], ax
    pop es
    pop bx
    pop ax
    ret
.endproc

;; Sounds the speaker.
;; In: BX = the length, in waves, CX = the length of half a wave
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
;; Also: KB_NOISE (JRTR83)
.proc MakeNoise
    sti
    push ax
    push bx
    push cx
    in al, BoardControl
    push ax
    ;; Also: LOOP01 (JRTR83)
    NextWave:
    and al, $FC
    out BoardControl, al
    push cx
    ;; Also: LOOP02 (JRTR83)
    FirstHalf:
    loop FirstHalf
    or al, 2
    out BoardControl, al
    pop cx
    push cx
    ;; Also: LOOP03 (JRTR83)
    SecondHalf:
    loop SecondHalf
    dec bx
    pop cx
    jnz NextWave
    pop ax
    out BoardControl, al
    pop cx
    pop bx
    pop ax
    ret
    .res $FE05B-*
.endproc

;; Where the PC's BIOS starts, for programs that jump there.
.proc ResetEntry
    jmp Reset
.endproc

;; Characters 128 to 255, with 8 bytes each, a row each from the top. The PC has them on no ROM of its own.
;; Also: CRT_CHARH (JRTR83)
HighFont:
    .include "HighFont.asm"
