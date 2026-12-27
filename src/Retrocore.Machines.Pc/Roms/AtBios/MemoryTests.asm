; retrocore: style=strict

;; The test of a block of memory in an IBM PC AT, and what the startup needs last: sending to the keyboard, and starting
;; the system from a disk.

;; Tests a block of memory: moves a bit through its first word, writes that word's bytes one at a time, fills the block
;; with four patterns, and at last with zeros. It looks for parity errors too, those that the page register <DmaPage0>
;; has bits for.
;; In: CX = the block's words, DS = its segment, ES = the same
;; Out: zero = set when it is good, AX = the bits that were wrong, or 0 after a parity error, SI = the place after the
;;     word, or 0 when the first word fails before the patterns (in the version of 1984 only in the test of its bytes),
;;     BX = the words
;; Also: STGTST_CNT (PCAT86)
.proc TestMemoryBlock
    mov bx, cx
    in al, BoardControl
.if VERSION = 1
    jmps *+2
.endif
    or al, PARITY_CHECKS_OFF            ; forget old parity errors
    out BoardControl, al
.if VERSION = 1
    jmps *+2
.endif
    and al, PARITY_CHECKS_ON
    out BoardControl, al
.if VERSION >= 2
    xor dx, dx
    mov cx, 16
    sub di, di
    sub si, si
    stc                                 ; the bit comes from the carry
.else
    mov dx, 1
    mov cx, 16
.endif
    ;; Also: C1 (PCAT86)
    NextBit:
.if VERSION >= 2
    rcl dx, 1
    mov [di], dx
.else
    sub di, di
    sub si, si
    mov ax, dx
    stosw
    sub si, si
    lodsw
    xor ax, dx
    jz BitGood
    jmp Done
    ;; Also: C1_A (PCAT86)
    BitGood:
    shl dx, 1
    loop NextBit
    sub di, di
    sub si, si
    sub ax, ax
    mov dx, $FF00
    stosw
    mov di, 1
    mov byte [di], $FF
    sub di, di
.endif
    mov ax, [di]
    xor ax, dx                          ; 0 when the word is good
.if VERSION >= 2
    loope NextBit
    jnz Done
    mov dx, $FF00
    mov [di], ax
    mov [di+1], dh                      ; the high byte alone
.else
    jz HighGood
    jmp Done
    ;; Also: C1_B (PCAT86)
    HighGood:
    sub di, di
    sub ax, ax
    mov dx, $00FF
    stosw
    sub di, di
    mov byte [di], $FF
    sub di, di
.endif
    mov ax, [di]
    xor ax, dx
    jnz Done
.if VERSION >= 2
    mov [di], ax
    mov [di], dh                        ; and the low one
    xchg dh, dl
    mov ax, [di]
    xor ax, dx
    jnz Done
    in al, BoardControl
.else
    out $89, al
    xchg al, ah
    jmps *+2
    out $8A, al
    in al, BoardControl
    and al, PARITY_ERRORS
.endif
    xchg al, ah
    in al, DmaPage0                     ; which of the two count
    and ah, al
.if VERSION >= 2
    mov ax, 0                           ; a parity error has no bits
.else
    in al, $8A
    xchg al, ah
    in al, $89
.endif
    jnz Done
    mov dx, $AA55                       ; then $55AA and $0101
    NextPattern:
    sub di, di
    sub si, si
    mov cx, bx
    mov ax, dx
    rep
    stosw
    mov cx, bx
    sub si, si
    NextWord:
    lodsw
    xor ax, dx
.if VERSION >= 2
    loope NextWord
    jnz Done
    in al, BoardControl
.else
    jnz Done
    loop NextWord
    out $89, al
    xchg al, ah
    jmps *+2
    out $8A, al
    in al, BoardControl
    and al, PARITY_ERRORS
.endif
    xchg al, ah
    in al, DmaPage0
    and ah, al
.if VERSION >= 2
    mov ax, 0
.else
    in al, $8A
    xchg al, ah
    in al, $89
.endif
    jnz Done
    and dx, dx
.if VERSION >= 2
    jz Done                             ; never, as no pattern is 0
.else
    jz Done2
.endif
    cmp dx, $55AA
    jz Pattern0101
    cmp dx, $0101
    jz AlternateWords
    mov dx, $55AA
    jmps NextPattern
.if VERSION = 1
    ;; Also: C8 (PCAT86)
    LastPattern:
    sub dx, dx
    jmps NextPattern
.endif
    ;; Also: C9 (PCAT86)
    Pattern0101:
    mov dx, $0101
    jmps NextPattern
    Done:
.if VERSION = 1
    ;; Also: C14 (PCAT86)
    Done2:
.endif
    ret

    ; Two words, $AAAA and $5555, by turns.
    ;; Also: C10 (PCAT86)
    AlternateWords:
    sub di, di
    mov cx, bx
    shr cx, 1
.if VERSION >= 2
    mov ax, %1010101010101010
    mov si, %0101010101010101
.endif
    ;; Also: C11 (PCAT86)
    FillPair:
.if VERSION >= 2
    xchg ax, si
    stosw
    xchg ax, si
.else
    mov ax, %0101010101010101
    stosw
    mov ax, %1010101010101010
.endif
    stosw
    loop FillPair
    sub si, si
    mov cx, bx
    shr cx, 1
.if VERSION >= 2
    mov di, %0101010101010101
    mov dx, %1010101010101010
.endif
    ;; Also: C12 (PCAT86)
    CheckPair:
    lodsw
.if VERSION >= 2
    xor ax, di
.else
    xor ax, %0101010101010101
.endif
    jnz Done
    lodsw
.if VERSION >= 2
    xor ax, dx
    loope CheckPair
    jnz Done
    in al, BoardControl
.else
    xor ax, %1010101010101010
    jnz Done
    loop CheckPair
    out $89, al
    xchg al, ah
    jmps *+2
    out $8A, al
    in al, BoardControl
    and al, PARITY_ERRORS
.endif
    xchg al, ah
    in al, DmaPage0
    and ah, al
    mov al, $32                         ; an error from here on, and that parity error, is told as 202
    out Checkpoint, al
.if VERSION >= 2
    mov ax, 0
    jnz Done
    dec ax
.else
    in al, $8A
    xchg al, ah
    in al, $89
    jnz Done
.endif

    ; The first and the last word $FFFF and the others 0. In the second pass <TestMemoryBlock>'s caller sees whether a
    ; block shows twice.
    sub di, di
    mov cx, bx
    sub cx, 2
.if VERSION >= 2
    stosw
    inc ax
.else
    mov ax, $FFFF
    stosw
    sub ax, ax
.endif
    rep
    stosw
.if VERSION >= 2
    dec ax
.else
    mov ax, $FFFF
.endif
    stosw
    sub si, si
    mov cx, bx
    sub cx, 2
    lodsw
    xor ax, $FFFF
.if VERSION >= 2
    jnz Done
.else
    jnz Bad
.endif
    CheckZero:
    lodsw
.if VERSION >= 2
    or ax, ax
    loope CheckZero
    jnz Done
.else
    xor ax, 0
    jnz Bad
    loop CheckZero
.endif
    lodsw
    xor ax, $FFFF
.if VERSION >= 2
    jnz Done
.else
    jnz Bad
.endif
    sub di, di                          ; 0 in the first and the last word too
    stosw
    mov di, $FFFE                       ; at the end of 64K, also when the block is smaller
    stosw
.if VERSION >= 2
    in al, BoardControl
.else
    out $89, al
    xchg al, ah
    jmps *+2
    out $8A, al
    in al, BoardControl
    and al, PARITY_ERRORS
.endif
    xchg al, ah
    in al, DmaPage0
    and ah, al
.if VERSION >= 2
    mov ax, 0
    jmps Done
.else
    in al, $8A
    xchg al, ah
    in al, $89
    jnz Bad
    jmp Done
    Bad:
    jmp Done
.endif
.endproc

;; Tells of an adapter's ROM whose sum is wrong: its address in a message, or beeps if it is a display adapter's.
;; In: DS = the ROM's segment
;; Keeps: AX, DX, ES
;; Also: ROM_ERR (PCAT86)
.proc RomError
    push dx
    push es
    push ax
    mov ax, BIOS_DATA
    mov es, ax
    pop ax
    push ax
    mov dx, ds
    es
    mov [FactoryErrors], dh
    cmp dx, $C800
    jl Beeps
    call PrintSegment
    mov si, RomErrorText-ROM_BASE
    call ShowError
    ;; Also: ROM_ERR_END (PCAT86)
    Done:
    pop ax
    pop es
    pop dx
    ret
    ;; Also: ROM_ERR_BEEP (PCAT86)
    Beeps:
    mov dx, $0102
    call ErrorBeeps
    jmps Done
.endproc

;; Sends a byte to the keyboard, and waits for its answer.
;; In: AL = the byte
;; Out: AL = the answer, CX = 0 if none came
;; Also: XMIT_8042 (PCAT86)
.proc SendToKeyboard
    xchg ah, al
    sub cx, cx
    ;; Also: XMITLOOP (PCAT86)
    WaitUntilFree:
    in al, KeyboardController
    test al, INPUT_FULL
    loopne WaitUntilFree
    jcxz Done
    xchg ah, al
    out KeyboardData, al
    sub cx, cx
    ;; Also: XMIT_1 (PCAT86)
    WaitUntilTaken:
    in al, KeyboardController
    mov ah, al
    test al, OUTPUT_FULL
    jz NoByte
    in al, KeyboardData                 ; a byte from before
    ;; Also: XMIT_2 (PCAT86)
    NoByte:
    test ah, INPUT_FULL
    loopne WaitUntilTaken
    jnz Done
    mov bl, 6                           ; times 65,536 reads
    sub cx, cx
    ;; Also: XMIT_3 (PCAT86)
    WaitForAnswer:
    in al, KeyboardController
    test al, OUTPUT_FULL
    loope WaitForAnswer
    jnz HaveAnswer
    dec bl
    jnz WaitForAnswer
    inc bl
    jmps Done
    ;; Also: XMIT_4 (PCAT86)
    HaveAnswer:
    sub cx, cx                          ; gives the controller time
    ;; Also: XMIT_5 (PCAT86)
    Wait:
    loop Wait
    in al, KeyboardData
    sub cx, 1                           ; not 0
    ;; Also: XMIT_EXIT (PCAT86)
    Done:
    ret
.endproc

;; Interrupt $19: starts the system. Reads the first sector of the first diskette drive, or of the first fixed disk, to
;; <BootSector>, and runs it. Without either it is Cassette BASIC that starts.
;; Also: BOOT_STRAP_1 (PCAT86)
.proc BootServices
.if VERSION >= 2
    mov ax, INTERRUPT_VECTORS
    mov ds, ax
    mov es, ax
.else
    sub ax, ax
    mov ds, ax
.endif

    ; The diskette services take their table from its vector.
    mov word [DisketteTableVector], DisketteParameters-ROM_BASE
    mov [DisketteTableVector+2], cs
.if VERSION >= 2
    xor ax, ax
    mov cx, 256                         ; words
    mov di, BootSector
    rep
    stosw
.else
    mov cx, 256                         ; words
    mov bx, BootSector
    ClearNext:
    mov [bx], ax
    add bx, 2
    loop ClearNext
.endif
    sti
    mov cx, 4                           ; tries
    TryDiskette:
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
    jnc Loaded                          ; carry = clear when it was read
    cmp ah, $80                         ; no diskette
    jz TryFixedDisk
    loop TryDiskette
    jmps TryFixedDisk
.if VERSION = 1
    nop
.endif
    Loaded:
.if VERSION >= 2
    ; A sector that begins with an instruction as ADD, or whose first words are all the same, is no program.
    cmp byte [BootSector], 6
    jb BadSector
    mov di, BootSector
    mov cx, 8                           ; words
.else
    cmp word [BootSector], 0
    je BadSector
    mov di, BootSector
    mov cx, 10                          ; words
.endif
    mov ax, [BootSector]
    Compare:
    add di, 2
    cmp ax, [di]
    loope Compare
    jz BadSector
    ;; Also: H4_A (PCAT86)
    Run:
    jmpf 0:BootSector
    TryFixedDisk:
    mov al, $44
    out Checkpoint, al
    call SetDataSegment
.if VERSION >= 2
    test byte [LastDataRate], COMBINED_ADAPTER
.else
    test byte [DriveKinds], COMBINED_ADAPTER
.endif
    mov ax, INTERRUPT_VECTORS           ; the flag stays
    mov ds, ax
    jz StartBasic
.if VERSION >= 2
    mov al, CmosDiagnostics
    call ReadCmos
.else
    mov al, CmosDiagnostics+NMI_OFF
    and al, $7F
    out CmosAddress, al
    jmps *+2
    in al, CmosData
.endif
    test al, CMOS_DISK_FAILED
    jnz StartBasic
    sub ax, ax
    sub dx, dx
    int $13                             ; resets the diskettes
    mov cx, 3                           ; tries
    ReadFixedDisk:
    push cx
    mov dx, $0080
    mov ax, $0201
    sub bx, bx
    mov es, bx
    mov bx, BootSector
    mov cx, 1
    int $13
    pop cx
    jc ResetFixedDisk
    cmp word [BootSector+510], $AA55    ; a fixed disk's sector ends with these
    jz Run
    ResetFixedDisk:
    push cx
    mov dx, $0080
    sub ax, ax
    int $13
    pop cx
    jc ResetAgain
    loop ReadFixedDisk
    StartBasic:
    mov al, $45
    out Checkpoint, al
    int $18
    ResetAgain:
    loop ResetFixedDisk                 ; as many times as tries are left
    jmps StartBasic
    BadSector:
    mov si, Error602Text-ROM_BASE
    call ShowError
    Halt:
    jmps Halt
.endproc
