; retrocore: style=strict

;; The start of the system, and what follows it: entries of the PC's BIOS, tables and messages.

;; Interrupt $19: starts the system. Reads the first sector of drive 0's diskette to <BootSector>, and runs it. Without
;; drives, or after four tries, it is Cassette BASIC that starts. The XT always has a drive, and a fixed disk's adapter
;; takes this interrupt over.
;; Also: BOOT_STRAP (PCTR83)
.proc BootServices
    sti
    ; The diskette services take their table from its vector.
    sub ax, ax
    mov ds, ax
    mov word [DisketteTableVector], DisketteTable-ROM_BASE
    mov [DisketteTableVector+2], cs
    mov cx, 4                           ; tries
    Try:
    push cx
    mov ah, 0
    int $13
    jc Check
    mov ax, $0201                       ; read one sector
    sub dx, dx
    mov es, dx
    mov bx, BootSector
    mov cx, 1                           ; track 0, sector 1
    int $13
    Check:
    pop cx
    jnc StartBootSector                 ; carry = clear when it was read
    loop Try
    StartBasic:
    int $18
.endproc

;; Runs the diskette's first sector.
;; Also: H4 (PCTR83)
.proc StartBootSector
    jmpf 0:BootSector
.endproc

    .res $FE729-*, $CC

;; What the 8250 divides its clock of 1.8432 MHz by, for 110, 150, 300, 600, 1,200, 2,400, 4,800 and 9,600 bits a
;; second.
;; Also: A1 (PCTR83)
BaudDivisors:
    .word 1047
    .word 768
    .word 384
    .word 192
    .word 96
    .word 48
    .word 24
    .word 12

;; Where the PC's BIOS has <SerialServices>, for programs that go there.
.proc OldSerial
    jmp SerialServices
.endproc

;; What function $C0 of <SystemServices> gives.
;; Also: CONF_TBL (PCAT86)
SystemDescription:
    .word 8                             ; the bytes that follow
    .byte XT_MODEL
    .byte XT_SUBMODEL
    .byte XT_REVISION
    .byte XT_FEATURES
    .byte 0, 0, 0, 0

;; Tells of a ROM whose sum is wrong: shows its segment, or for one below $C8000, a display's, beeps once long and twice
;; short.
;; In: DS = the ROM's segment, ES = <BIOS_DATA>, or <FactoryError> isn't set
;; Keeps: AX, DX
;; Also: ROM_ERR (XTTR83)
.proc RomError
    push dx
    push ax
    mov dx, ds
    es
    mov [FactoryError], dh
    cmp dx, $C800
    jl BeepOnly
    call PrintSegment
    mov si, RomMessage-ROM_BASE
    call PrintMessage
    ;; Also: ROM_ERR_END (XTTR83)
    Done:
    pop ax
    pop dx
    ret
    ;; Also: ROM_ERR_BEEP (XTTR83)
    BeepOnly:
    mov dx, $0102
    call ErrorBeeps
    jmps Done
.endproc

;; What the startup shows after a fault, and waits for the key.
;; Also: F3D (XTTR83)
ResumeMessage:
    .byte "ERROR. (RESUME = ", $22, "F1", $22, " KEY)", CARRIAGE_RETURN, LINE_FEED
.if VERSION >= 2

;; Shows a number of kilobytes as three digits, and <MemoryGoodMessage>.
;; In: AX = the number
;; Keeps: AX, SI
.proc ShowMemorySize
    push ax
    mov bx, 10
    mov cx, 3
    ;; Also: DECIMAL_LOOP (XTTR83)
    NextDigit:
    xor dx, dx
    div bx
    or dl, '0'
    push dx
    loop NextDigit
    mov cx, 3
    ;; Also: PRT_DEC_LOOP (XTTR83)
    ShowDigit:
    pop ax
    call PrintCharacter
    loop ShowDigit
    mov cx, MEMORY_GOOD_LENGTH
    mov si, MemoryGoodMessage-ROM_BASE
    ;; Also: KB_LOOP (XTTR83)
    ShowCharacter:
    cs
    mov al, [si]
    inc si
    call PrintCharacter
    loop ShowCharacter
    pop ax
    ret
.endproc
.endif

    .res $FE82E-*, $CC

;; Where the PC's BIOS has <KeyboardServices>, for programs that go there.
.proc OldKeyboard
    jmp KeyboardServices
.endproc

    .res $FE987-*, $CC

;; Where the PC's BIOS has <KeyboardInterrupt>, for programs that go there.
.proc OldKeyboardInterrupt
    jmp KeyboardInterrupt
.endproc

;; The keyboard is bad.
;; Also: F1 (XTTR83)
KeyboardMessage:
    .byte " 301", CARRIAGE_RETURN, LINE_FEED

;; The diskette controller or drive 0 is bad.
;; Also: F3 (XTTR83)
DisketteMessage:
    .byte "601", CARRIAGE_RETURN, LINE_FEED
