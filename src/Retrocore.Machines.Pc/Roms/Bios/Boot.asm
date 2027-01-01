; retrocore: style=strict

;; Starting the system from a diskette.

.if VERSION = 3

;; Runs the diskette's first sector.
;; Also: H4 (PCTR83)
.proc StartBootSector
    jmpf 0:BootSector
    .res $FE6F2-*, $FF
.endproc
.endif

;; Interrupt $19: starts the system. Reads the first sector of drive 0's diskette to <BootSector>, and runs it. Without
;; drives, or after four tries, it is Cassette BASIC that starts. The XT always has a drive, and a fixed disk's adapter
;; takes this interrupt over.
;; Also: BOOT_STRAP (PCTR83)
.proc BootServices
    sti
.if VERSION >= 3
    ; The diskette services take their table from its vector.
    sub ax, ax
    mov ds, ax
    mov word [DisketteTableVector], DisketteTable-ROM_BASE
    mov [DisketteTableVector+2], cs
.if VERSION = 3
    mov ax, [BIOS_DATA*16+Equipment]
.endif
.else
    mov ax, BIOS_DATA
    mov ds, ax
    mov ax, [Equipment]
.endif
.if VERSION <= 3
    test al, 1
    jz StartBasic
.endif
    mov cx, 4                           ; tries
    Try:
    push cx
    mov ah, 0
    int $13
    jc Check
.if VERSION >= 3
    mov ax, $0201                       ; read one sector
    sub dx, dx
    mov es, dx
    mov bx, BootSector
    mov cx, 1                           ; track 0, sector 1
.else
    mov ah, 2
    mov bx, 0
    mov es, bx
    mov bx, BootSector
    mov dx, 0
    mov cx, 1
    mov al, 1
.endif
    int $13
    Check:
    pop cx
    jnc StartBootSector                 ; carry = clear when it was read
    loop Try
    StartBasic:
    int $18
.if VERSION = 3
    .res $FE729-*, $FF
.endif
.endproc

.if VERSION != 3

;; Runs the diskette's first sector.
;; Also: H4 (PCTR83)
.proc StartBootSector
    jmpf 0:BootSector
.if VERSION >= 4
    .res $FE729-*, $FF
.endif
.endproc
.endif
