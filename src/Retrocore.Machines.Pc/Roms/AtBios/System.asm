; retrocore: style=strict

;; What the machine has, and the interrupt that can't be masked.

;; Interrupt $12.
;; Out: AX = <MemorySize>
;; Keeps: DS
;; Also: MEMORY_SIZE_DET_1 (PCAT86)
.proc ReadMemorySize
    sti
    push ds
    call SetDataSegment
    mov ax, [MemorySize]
    pop ds
    iret
.endproc

;; Interrupt $11.
;; Out: AX = <Equipment>
;; Keeps: DS
;; Also: EQUIPMENT_1 (PCAT86)
.proc ReadEquipment
    sti
    push ds
    call SetDataSegment
    mov ax, [Equipment]
    pop ds
    iret
.endproc

;; Interrupt 2: shows a memory's parity error, finds its segment if it can, and halts. The memory on the board and the
;; memory on the expansion bus have a message each. The segment has `(S)` after it, and `?????` stands for one that
;; isn't found.
;; Keeps: AX
;; Also: NMI_INT_1 (PCAT86)
.proc NmiInterrupt
    push ax
.if VERSION = 1
    in al, Checkpoint                   ; counts these interrupts
    inc al
    jmps *+2
    out Checkpoint, al
.endif
    in al, BoardControl
    test al, PARITY_ERRORS
.if VERSION >= 2
    jnz IsParity

    ; Something else: let the next one through, and go on.
    mov al, ClockStatusD
    call ReadCmos
    pop ax
    iret
    ;; Also: NMI_1 (PCAT86)
    IsParity:
    push ax
    mov al, ClockStatusD+NMI_OFF        ; holds off the next one
    out CmosAddress, al
.else
    mov ah, al
    jnz HaveError
    jmp Done
    ;; Also: NMI_1 (PCAT86)
    HaveError:
.endif
    mov al, KEYBOARD_OFF                ; no keys any more
    call SendToController
.if VERSION >= 2
    call SetDataSegment
.else
    in al, KeyboardData
    mov al, READ_INPUTS
    call SendToController
    call WaitForController
    in al, KeyboardData
    out Checkpoint, al                  ; <Checkpoint>
    mov dx, BIOS_DATA
    mov ds, dx
    mov si, ParityCheck2Text-ROM_BASE
    test ah, $40
    jnz HaveMessage
    mov si, ParityCheck1Text-ROM_BASE
    ;; Also: NMI_2 (PCAT86)
    HaveMessage:
.endif
    mov ah, 0                           ; sets the mode again, which clears the display
    mov al, [DisplayMode]               ; sets the mode again, which clears the display
    int $10
.if VERSION >= 2
    pop ax
    mov si, ParityCheck1Text-ROM_BASE
    test al, BOARD_PARITY_ERROR
    jz TryAdapter
    push ax
    call PrintMessage
    pop ax
    ;; Also: NMI_2 (PCAT86)
    TryAdapter:
    mov si, ParityCheck2Text-ROM_BASE
    test al, ADAPTER_PARITY_ERROR
    jz Search
    call PrintMessage

    ; Forget what there was, and read all of the memory until it comes again.
    ;; Also: NMI_3 (PCAT86)
    Search:
    in al, BoardControl
.else
    call PrintMessage
    mov al, $FF
    out CmosAddress, al

    ; Forget what there was, and read all of the memory until it comes again.
    in al, BoardControl
    jmps *+2
.endif
    or al, PARITY_CHECKS_OFF
    out BoardControl, al
.if VERSION = 1
    jmps *+2
.endif
    and al, PARITY_CHECKS_ON
    out BoardControl, al
.if VERSION = 1
    mov bx, [MemorySize]
.endif
    cld
    sub dx, dx
.if VERSION >= 2
    sub si, si
    in al, BoardControl                 ; it can't be cleared, so it says nothing
    test al, PARITY_ERRORS
    jnz NotFound
    mov bx, [MemorySize]                ; K
    ;; Also: NMI_4 (PCAT86)
    NextBlock:
    mov ds, dx
    mov cx, $4000*2                     ; words
.else
    ; Read the memory until the error comes again.
    ;; Also: NMI_LOOP (PCAT84)
    NextBlock:
    mov ds, dx
    mov es, dx
    mov cx, $4000*2
    sub si, si
.endif
    rep
    lodsw
    in al, BoardControl
.if VERSION >= 2
    test al, PARITY_ERRORS
    jnz ShowSegment
    add dh, $10                         ; 64K up
    sub bx, 64                          ; K
    ja NextBlock
    ;; Also: NMI_5 (PCAT86)
    NotFound:
    mov si, NoAddressText-ROM_BASE
.else
    xchg al, ah

    ; The board has the first 256K, or 512K if its jumper says so. The rest is on an adapter.
    cmp dx, $4000
    jb OnBoard
    cmp dx, $8000
    jae OnAdapter
    in al, Checkpoint
    test al, BOARD_MEMORY_256K
    jz OnAdapter
    ;; Also: NMI_3 (PCAT86)
    OnBoard:
    test ah, BOARD_PARITY_ERROR
    jmps CheckBlock
    nop
    ;; Also: NMI_4 (PCAT86)
    OnAdapter:
    test ah, ADAPTER_PARITY_ERROR
    ;; Also: NMI_5 (PCAT86)
    CheckBlock:
    jnz ShowSegment
    add dx, $1000
    sub bx, 64                          ; K
    jnz NextBlock
    mov si, NoAddressText-ROM_BASE
.endif
    call PrintMessage
    cli
    hlt
.if VERSION >= 2
    ;; Also: NMI_6 (PCAT86)
    ShowSegment:
.else
    ;; Also: PRT_NMI (PCAT84)
    ShowSegment:
    mov dx, ds
.endif
    call PrintSegment
    mov al, '('
    call PrintCharacter
    mov al, 'S'
    call PrintCharacter
    mov al, ')'
    call PrintCharacter
    cli
    hlt
.if VERSION = 1
    ; Let the next one through, and go on.
    Done:
    mov al, $8F
    out CmosAddress, al
    jmps *+2
    mov al, $0F
    out CmosAddress, al
    pop ax
    iret
.endif
.endproc

.if VERSION = 1

;; Sets the timer's ticks since midnight by the clock, unless the clock doesn't go. A time that can't be is error 163.
;; Also: SET_TOD (PCAT86)
.proc SetTimeOfDay
    pusha
    push ds
    mov ax, BIOS_DATA
    mov ds, ax
    sub ax, ax
    mov [MidnightPassed], al
    mov [Ticks], ax
    mov [TicksHigh], ax
    mov al, $0E
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    and al, $C4
    jnz Done
    sub cx, cx
    ;; Also: UIP (PCAT86)
    WaitForUpdate:
    mov al, $0A
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $80
    jz ReadTime
    loop WaitForUpdate
    jmps Done
    nop
    ;; Also: READ_SEC (PCAT84)
    ReadTime:
    mov al, ClockSeconds
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp al, $59
    ja ReportBadTime
    call DecimalToBinary
    mov bl, $12
    mul bl
    mov cx, ax
    mov al, ClockMinutes
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp al, $59
    ja ReportBadTime
    call DecimalToBinary
    mov bx, $0444
    mul bx
    add ax, cx
    mov cx, ax
    mov al, ClockHours
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp al, $23
    ja ReportBadTime
    call DecimalToBinary
    mov dx, ax
    mov bl, 7
    mul bl
    add ax, cx
    adc dx, 0
    mov [TicksHigh], dx
    mov [Ticks], ax
    ;; Also: POD_DONE (PCAT86)
    Done:
    cli
    in al, InterruptMask
    and al, $FE
    out InterruptMask, al
    sti
    pop ds
    popa
    ret
.endproc

;; Shows error 163, and keeps that the clock has no good time.
;; Also: TOD_ERROR (PCAT86)
.proc ReportBadTime
    pop ds
    popa
    mov si, Error163Text-ROM_BASE
    call ShowError
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    in al, CmosData
    or al, CMOS_BAD_TIME
    xchg al, ah
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    out CmosData, al
    ret
.endproc

;; Turns two decimal digits into a number.
;; In: AL = the digits, one in each half
;; Out: AX = the number
;; Also: CVT_BINARY (PCAT86)
.proc DecimalToBinary
    mov ah, al
    shr ah, 4
    and al, $0F
    aad
    ret
.endproc
.endif
