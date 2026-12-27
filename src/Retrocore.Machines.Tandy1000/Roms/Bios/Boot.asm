; retrocore: style=strict

;; Starting the system from a disk.

;; Interrupt $19: starts the first sector of the first diskette drive, at $07C00. After five tries without one, it is
;; <StartWithoutSystem>'s turn.
.proc BootServices
    ; The interrupt's return isn't wanted.
    pop cx
    pop cx
    pop cx
    mov cx, 5

    ; Reset, and then read track 0, sector 1 of head 0.
    Try:
    sti
    push cx
    mov ah, 0
    int $13
    mov bx, $7C00
    mov ax, 0
    mov es, ax
    mov dl, 0
    mov dh, 0
    mov ch, 0
    mov cl, 1
    mov al, 1
    mov ah, 2
    int $13
    pop cx
    jae Start
    loop Try
    int $18
    jmps BootServices
    Start:
    cs
    jmpf [BootSector-ROM_BASE]
.if VERSION = 1
    .res $FE729-*
.endif
.endproc

.if VERSION = 2

;; Where the sector starts.
BootSector:
    .word $7C00, 0
    .res $FE729-*, $FF
.endif
