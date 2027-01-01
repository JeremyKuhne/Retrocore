; retrocore: style=strict
;; Starting a system from a disk: INT 19h and INT 18h.

;; How often to try a diskette. The first try says that it is a new one.
DISKETTE_TRIES = 4

;; Reads the first sector of drive A, or else of the first fixed disk, and starts it: INT 19h.
.proc Boot
    sti
    cld
    sub ax,ax
    mov ss,ax
    mov sp,BOOT_ADDRESS
    mov ds,ax
    mov es,ax

    ; Is there a diskette?
    int $11
    test al,$01
    jz FixedDisk
    mov di,DISKETTE_TRIES
    sub dx,dx
    sub ah,ah
    int $13
    Try:
    call ReadBootSector
    jnc Go
    cmp ah,$80
    je FixedDisk
    sub ah,ah
    int $13
    dec di
    jnz Try

    ; A fixed disk's sector has a mark at its end.
    FixedDisk:
    mov dx,$0080
    call ReadBootSector
    jc None
    cmp word [BOOT_ADDRESS + 510],$AA55
    je Go
    None:
    int $18

    Go:
    jmpf $0000:BOOT_ADDRESS
.endproc

;; Reads a drive's first sector to <BOOT_ADDRESS>.
;; In: DL = the drive
;;     ES = 0
;; Out: carry = set on an error
;;      AH = the error
.proc ReadBootSector
    mov dh,0
    mov cx,$0001
    mov bx,BOOT_ADDRESS
    mov ax,$0201
    int $13
    ret
.endproc

;; Asks for a disk, and tries again after a key: INT 18h, which starts a PC's Cassette BASIC.
.proc NoSystem
    sti
    cld
    mov si,NoSystemText - ROM_BASE
    call ShowText
    mov ah,0
    int $16
    int $19
.endproc

;; What <NoSystem> shows.
NoSystemText:
    .byte "No disk to start from. Insert one and press a key.", 13, 10, 0
