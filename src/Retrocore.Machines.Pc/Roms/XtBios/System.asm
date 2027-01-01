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

    .res $FF84D-*, $CC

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

    .res $FF859-*, $CC

;; Where the PC's BIOS has <SystemServices>, for programs that go there.
.proc OldSystem
    jmp SystemServices
.endproc

;; Interrupt 2: shows a memory's parity error, finds its segment if it can, and halts. The memory on the board and the
;; memory on the expansion bus have a message each. The segment has `(S)` after it, and `?????` stands for one that
;; isn't found.
;; Keeps: AX
;; Also: NMI_INT_1 (PCAT86)
.proc NmiInterrupt
    push ax
    in al, BoardStatus
    test al, PARITY_ERRORS
.if VERSION >= 2
    jnz IsParity

    ; Something else: let the next one through, and go on.
    pop ax
    iret
    ;; Also: NMI_1 (PCAT86)
    IsParity:
    push ax
    xor ax, ax                          ; holds off the next one
    out NmiMask, al
    call SetDataSegment
    mov al, [DisplayMode]               ; sets the mode again, which clears the display
    int $10
    pop ax
    mov si, ParityCheck1Text-ROM_BASE
    test al, BOARD_PARITY_ERROR
    jz TryAdapter
    push ax
    call PrintText
    pop ax
    ;; Also: NMI_2 (PCAT86)
    TryAdapter:
    mov si, ParityCheck2Text-ROM_BASE
    test al, ADAPTER_PARITY_ERROR
    jz Search
    call PrintText

    ; Forget what there was, and read all of the memory until it comes again.
    ;; Also: NMI_3 (PCAT86)
    Search:
    in al, BoardControl
    or al, $30
    out BoardControl, al
    and al, $CF
    out BoardControl, al
    cld
    sub dx, dx
    in al, BoardStatus
    test al, PARITY_ERRORS
    jnz NotFound                        ; it can't be cleared, so it can't tell where
    mov bx, [MemorySize]                ; K
    ;; Also: NMI_4 (PCAT86)
    NextBlock:
    mov ds, dx
    sub si, si
    mov cx, 8                           ; words: a paragraph
    rep
    lodsw
    in al, BoardStatus
    test al, PARITY_ERRORS
    jnz ShowSegment
    inc dx                              ; the next paragraph
    test dx, $0FFF
    jnz NextBlock
    sub bx, 64                          ; K
    ja NextBlock
    ;; Also: NMI_5 (PCAT86)
    NotFound:
    mov si, NoAddressText-ROM_BASE
    call PrintText
    cli
    hlt
    ;; Also: NMI_6 (PCAT86)
    ShowSegment:
    call PrintSegment
    cli
    hlt
.else
    jnz IsParity
    jmps Done
    nop
    ;; Also: NMI_1 (PCAT86)
    IsParity:
    mov dx, BIOS_DATA
    mov ds, dx
    mov si, ParityCheck2Text-ROM_BASE
    test al, ADAPTER_PARITY_ERROR
    jnz ShowMessage
    mov si, ParityCheck1Text-ROM_BASE
    ShowMessage:
    mov ah, 0
    mov al, [DisplayMode]               ; sets the mode again, which clears the display
    int $10
    call PrintText
    mov al, 0                           ; holds off the next one
    out NmiMask, al

    ; Forget what there was, and read all of the memory until it comes again.
    in al, BoardControl
    or al, $30
    out BoardControl, al
    and al, $CF
    out BoardControl, al
    mov bx, [MemorySize]                ; K
    cld
    sub dx, dx
    ;; Also: NMI_4 (PCAT86)
    NextBlock:
    mov ds, dx
    mov es, dx
    mov cx, $4000                       ; bytes
    sub si, si
    rep
    lodsb
    in al, BoardStatus
    and al, PARITY_ERRORS
    jnz ShowSegment
    add dx, $0400                       ; 16K up
    sub bx, 16                          ; K
    jnz NextBlock
    mov si, NoAddressText-ROM_BASE
    call PrintText
    cli
    hlt
    ;; Also: NMI_6 (PCAT86)
    ShowSegment:
    mov dx, ds
    call PrintSegment
    cli
    hlt
    ;; Also: D14 (XTTR83)
    Done:
    pop ax
    iret
.endif
.endproc

;; Adds up 64K, which is all of this ROM.
;; In: DS:BX = the ROM
;; Out: zero = set when the sum is 0, AL = the sum, BX = after the ROM, CX = 0
;; Keeps: AH, DX
;; Also: ROS_CHECKSUM (XTTR83)
.proc ChecksumRom
    mov cx, 0
    ; Falls into <ChecksumBytes>.
.endproc

;; Adds up bytes, as <ChecksumRom> does.
;; In: DS:BX = the bytes, CX = how many
;; Out: zero = set when the sum is 0, AL = the sum, BX = after the bytes, CX = 0
;; Keeps: AH, DX
;; Also: ROS_CHECKSUM_CNT (XTTR83)
.proc ChecksumBytes
    xor al, al
    ;; Also: C26 (XTTR83)
    NextByte:
    add al, [bx]
    inc bx
    loop NextByte
    or al, al
    ret
.endproc

;; The board is bad: its interrupt controller, its timer, or the refresh.
;; Also: E0 (XTTR83)
BoardMessage:
    .byte "101", CARRIAGE_RETURN, LINE_FEED

;; What follows the segment of bad memory, and the bits that were wrong.
;; Also: E1 (XTTR83)
MemoryMessage:
    .byte " 201", CARRIAGE_RETURN, LINE_FEED

;; What follows the segment of a ROM whose sum is wrong.
;; Also: F3A (XTTR83)
RomMessage:
    .byte "ROM", CARRIAGE_RETURN, LINE_FEED

;; The expansion unit is bad.
;; Also: F3C (XTTR83)
ExpansionMessage:
    .byte "1801", CARRIAGE_RETURN, LINE_FEED
.if VERSION >= 2

;; A parity error in the board's memory.
;; Also: D1 (PCAT86)
ParityCheck1Text:
    .byte "PARITY CHECK 1", CARRIAGE_RETURN, LINE_FEED
.endif

;; A parity error in the memory on an adapter.
;; Also: D2 (PCAT86)
ParityCheck2Text:
    .byte "PARITY CHECK 2", CARRIAGE_RETURN, LINE_FEED
.if VERSION = 1

;; A parity error in the board's memory.
;; Also: D1 (PCAT86)
ParityCheck1Text:
    .byte "PARITY CHECK 1", CARRIAGE_RETURN, LINE_FEED
.endif

;; In place of the address after a parity error, when it can't be found.
;; Also: D2A (PCAT86)
NoAddressText:
    .byte "?????", CARRIAGE_RETURN, LINE_FEED

;; The timer's interrupt in the factory's tests, by <TickVector>: turns a light that hangs on the keyboard's
;; clock on or off.
;; Keeps: AX
;; Also: BLINK_INT (XTTR83)
.proc BlinkInterrupt
    sti
    push ax
    in al, BoardControl
.if VERSION >= 2
    xor al, $40
.else
    mov ah, al
    not al
    and al, %01000000
    and ah, %10111111
    or al, ah
.endif
    out BoardControl, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop ax
    iret
.endproc

;; Checks the sum of an adapter's ROM, and calls its first instruction, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM, ES = <BIOS_DATA>, if the ROM leaves it
;; Also: ROM_CHECK (XTTR83)
.proc StartRom
    mov ax, BIOS_DATA
    mov es, ax
    sub ah, ah
    mov al, [bx+2]                      ; its length, in units of 512 bytes
    mov cl, 9
    shl ax, cl
    mov cx, ax
    push cx

    ; The segment after it.
    mov cx, 4
    shr ax, cl
    add dx, ax
    pop cx
    call ChecksumBytes
    jz Good
    call RomError
    jmps Done
.if VERSION = 1
    nop
.endif
    ;; Also: ROM_CHECK_1 (XTTR83)
    Good:
    push dx
    es
    mov word [RomEntry], 3
    es
    mov [RomEntry+2], ds
    es
    callf [RomEntry]
    pop dx
    ;; Also: ROM_CHECK_END (XTTR83)
    Done:
    ret
.endproc

;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0, CL = 4
;; Also: XPC_BYTE (XTTR83)
.proc PrintByte
    push ax
    mov cl, 4
    shr al, cl
    call PrintDigit
    pop ax
    and al, $0F
    ; Falls into <PrintDigit>.
.endproc

;; Shows a hexadecimal digit.
;; In: AL = the digit, 0 to 15
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XLAT_PR (XTTR83)
.proc PrintDigit
    add al, $90                         ; $90 to $99, or $9A and up, where DAA then carries
    daa
    adc al, $40
    daa                                 ; $30 and up, or with the carry $41 and up
    ; Falls into <PrintCharacter>.
.endproc

;; Shows a character on the page that shows, which is page 0 in the tests.
;; In: AL = the character
;; Out: AH = <DisplayMode>, BH = 0
;; Also: PRT_HEX (XTTR83)
.proc PrintCharacter
    mov ah, 14
    mov bh, 0
    int $10
    ret
.endproc

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (XTTR83)
PossiblePrinters:
    .word $03BC
    .word $0378
    .word $0278
PossiblePrintersEnd:

;; Shows a fault's message. With switch 1 on it halts then, with <FactoryError> at <StartupCode>.
;; In: SI = the message, in the BIOS's segment
;; Out: BP = not 0, which tells <SetBuffer> that there was a fault
;; Keeps: DS
;; Also: E_MSG (XTTR83)
.proc PrintMessage
    mov bp, si
    call PrintText
    push ds
    call SetDataSegment
    mov al, [Equipment]
    and al, 1
    jnz Done
    ;; Also: MFG_HALT (XTTR83)
    Halt:
    cli
    mov al, $89                         ; A and B out
    out BoardModes, al
    mov al, %10000101
    out BoardControl, al
    mov al, [FactoryError]
    out StartupCode, al
    hlt
    ;; Also: G12 (XTTR83)
    Done:
    pop ds
    ret
.endproc

;; Shows text, up to its <LINE_FEED>.
;; In: SI = the text, in the BIOS's segment
;; Out: AL = <LINE_FEED>, SI = after the text
;; Keeps: DS
;; Also: P_MSG (XTTR83)
.proc PrintText
    ;; Also: G12A (XTTR83)
    NextCharacter:
    cs
    mov al, [si]
    inc si
    push ax
    call PrintCharacter
    pop ax
    cmp al, LINE_FEED
    jne NextCharacter
    ret
.endproc

;; Beeps to tell of a fault, or that the startup's tests are over. In the factory's tests, it halts after the long
;; beeps as <PrintMessage> does.
;; In: DH = the number of long beeps, DL = the number of short ones
;; Keeps: DS
;; Also: ERR_BEEP (XTTR83)
.proc ErrorBeeps
    pushf
    cli
    or dh, dh
    jz ShortBeep
    ;; Also: G1 (PCAT86)
    LongBeep:
    mov bl, 112                         ; 1.75 seconds of 932 Hz
    mov cx, 1280
    call Beep
    mov cx, 49715                       ; three quarters of a second
    call WaitForRefreshes
    dec dh
    jnz LongBeep
    push ds
    call SetDataSegment
    cmp byte [FactoryTest], 1
    pop ds
    je PrintMessage::Halt
    ;; Also: G3 (XTTR83)
    ShortBeep:
    mov bl, 18                          ; 0.3 seconds of 988 Hz
    mov cx, 1208
    call Beep
    mov cx, 33144                       ; half a second
    call WaitForRefreshes
    dec dl
    jnz ShortBeep
    mov cx, 33144
    call WaitForRefreshes
    popf
    ret
.endproc

;; Resets the keyboard, and reads what it answers.
;; In: DS = 0
;; Out: BL = the scan code, $AA from a keyboard that is well, CX = 0 if none came
;; Also: KBD_RESET (XTTR83)
.proc ResetKeyboard
    mov al, $08                         ; its clock low
    out BoardControl, al
    mov cx, 10582                       ; 38 milliseconds, of which it needs 20
    ;; Also: G8 (XTTR83)
    Hold:
    loop Hold
    mov al, $C8
    out BoardControl, al
    ; Falls into <ReadScanCode>.
.endproc

;; Waits up to half a second for a scan code, with only the keyboard's interrupt on.
;; In: DS = 0
;; Out: BL = the scan code, CX = 0 if none came
;; Also: SP_TEST (XTTR83)
.proc ReadScanCode
    mov al, $48                         ; its clock high, and its data let through
    out BoardControl, al
    mov al, $FD
    out InterruptMask, al
    mov byte [BIOS_DATA*16+InterruptSeen], 0
    sti                                 ; interrupts on, for <UnexpectedInterrupt> to tell of it
    sub cx, cx
    ;; Also: G9 (XTTR83)
    Wait:
    test byte [BIOS_DATA*16+InterruptSeen], %00000010
    jnz Read
    loop Wait
    ;; Also: G10 (XTTR83)
    Read:
    in al, KeyboardData
    mov bl, al
    mov al, $C8                         ; clear it for the next
    out BoardControl, al
    ret
.endproc

;; Out: DS = <BIOS_DATA>
;; Keeps: AX
;; Also: DDS (PCAT86)
.proc SetDataSegment
    cs
    mov ds, [BiosDataSegment-ROM_BASE]
    ret
.endproc

;; The segment of the BIOS's variables.
BiosDataSegment:
    .word BIOS_DATA

;; Interrupt 8: a tick of the timer. Counts the time and the days, turns the diskette drives' motors off when their time
;; is up, and calls interrupt $1C, which a program may take.
;; Keeps: AX, DX, DS
;; Also: TIMER_INT (PCTR83)
.proc TimerInterrupt
    sti
    push ds
    push ax
    push dx
    mov ax, BIOS_DATA
    mov ds, ax
    inc word [Ticks]
    jnz HaveTime
    inc word [TicksHigh]

    ; 24 hours are $1800B0 ticks.
    HaveTime:
    cmp word [TicksHigh], 24
    jnz CountMotor
    cmp word [Ticks], $00B0
    jnz CountMotor
    sub ax, ax
    mov [TicksHigh], ax
    mov [Ticks], ax
    mov byte [MidnightPassed], 1
    inc word [Days]
    ;; Also: T5 (PCAT86)
    CountMotor:
    dec byte [MotorCount]
    jnz Finish
    and byte [MotorsOn], $F0
    mov al, $0C                         ; interrupts and DMA on, and no motor
    mov dx, DisketteControl
    out dx, al
    Finish:
    int $1C
    cli
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop dx
    pop ax
    pop ds
    iret
.endproc

    .res $FFA6E-*, $CC
