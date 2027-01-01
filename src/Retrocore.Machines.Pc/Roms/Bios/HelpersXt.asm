; retrocore: style=strict

;; What the startup of the PC XT shares with its tests, in the place of the PC's cassette services.

;; Interrupt $15: the cassette's services on the PC. The XT has no cassette, and answers that there is no such function.
;; Out: carry = set, AH = $86
;; Keeps: AL, BX, CX, DX, DS
;; Also: CASSETTE_IO (XTTR83)
.proc CassetteServices
    stc
    mov ah, $86
    retf 2                              ; drops the flags that the interrupt saved
.endproc

;; Interrupt 2: shows a memory's parity error, looks for the 16K that has it, and halts. After the address it shows S
;; for the system unit's memory, or E for the expansion unit's.
;; Keeps: AX
;; Also: NMI_INT (XTTR83)
.proc NmiInterrupt
    push ax
    in al, BoardStatus
    test al, $C0                        ; either of them
    jnz ParityError
    jmp Done                            ; neither, so it is not the memory
    ;; Also: NMI_1 (XTTR83)
    ParityError:
    mov dx, BIOS_DATA
    mov ds, dx
    mov si, ExpansionParityMessage-ROM_BASE
    nop
    test al, $40
    jnz Show
    mov si, BoardParityMessage-ROM_BASE
    nop
    ;; Also: D13 (XTTR83)
    Show:
    mov ah, 0
    mov al, [DisplayMode]
    int $10
    call PrintText

    ; Clear the latches, and read all of the memory until one of them sets again.
    mov al, 0
    out NmiMask, al
    in al, BoardControl
    or al, $30
    out BoardControl, al
    and al, $CF
    out BoardControl, al
    mov bx, [MemorySize]
    cld
    sub dx, dx
    ;; Also: NMI_LOOP (XTTR83)
    NextBlock:
    mov ds, dx
    mov es, dx
    mov cx, $4000
    sub si, si
    rep
    lodsb
    in al, BoardStatus
    and al, $C0
    jnz Found
    add dx, $0400
    sub bx, 16
    jnz NextBlock
    mov si, UnknownAddressMessage-ROM_BASE
    nop
    call PrintText
    cli
    hlt

    ; The memory that goes away with the expansion unit is in it.
    ;; Also: PRT_NMI (XTTR83)
    Found:
    mov dx, ds
    call PrintSegment
    mov dx, ExpansionEnable
    mov al, 0
    out dx, al
    mov al, '('
    call PrintCharacter
    mov ax, $A55A
    mov cx, ax
    sub bx, bx
    mov [bx], ax
    nop
    nop
    mov ax, [bx]
    cmp ax, cx
    je InSystemUnit
    mov al, 'E'
    call PrintCharacter
    jmps Halt
    ;; Also: SYS_BOX_ERR (XTTR83)
    InSystemUnit:
    mov al, 'S'
    call PrintCharacter
    ;; Also: HLT_NMI (XTTR83)
    Halt:
    mov al, ')'
    call PrintCharacter
    cli
    hlt
    ;; Also: D14 (XTTR83)
    Done:
    pop ax
    iret
.endproc

;; Adds up the 8K of a ROM.
;; In: DS:BX = the ROM
;; Out: zero = set when the sum is 0, AL = the sum, BX = after the ROM, CX = 0
;; Keeps: AH, DX
;; Also: ROS_CHECKSUM (XTTR83)
.proc ChecksumRom
    mov cx, $2000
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

;; A parity error in the memory on the expansion bus.
;; Also: D1 (XTTR83)
ExpansionParityMessage:
    .byte "PARITY CHECK 2", CARRIAGE_RETURN, LINE_FEED

;; A parity error in the board's memory.
;; Also: D2 (XTTR83)
BoardParityMessage:
    .byte "PARITY CHECK 1", CARRIAGE_RETURN, LINE_FEED

;; A parity error that didn't come again.
;; Also: D2A (XTTR83)
UnknownAddressMessage:
    .byte "?????", CARRIAGE_RETURN, LINE_FEED

;; The timer's interrupt in the factory's tests, by its own vector in version 4 and by <TickVector> in 5: turns a
;; light that hangs on the keyboard's clock on or off.
;; Keeps: AX
;; Also: BLINK_INT (XTTR83)
.proc BlinkInterrupt
    sti
    push ax
    in al, BoardControl
    mov ah, al
    not al
    and al, %01000000
    and ah, %10111111
    or al, ah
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
    nop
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
    push ds
    call SetDataSegment
    or dh, dh
    jz ShortBeep
    ;; Also: G1 (XTTR83)
    LongBeep:
    mov bl, 6
    call Beep
    ;; Also: G2 (XTTR83)
    WaitAfterLong:
    loop WaitAfterLong
    dec dh
    jnz LongBeep
    cmp byte [FactoryTest], 1
    jne ShortBeep
    jmps PrintMessage::Halt
    ;; Also: G3 (XTTR83)
    ShortBeep:
    mov bl, 1
    call Beep
    ;; Also: G4 (XTTR83)
    WaitAfterShort:
    loop WaitAfterShort
    dec dl
    jnz ShortBeep
    ;; Also: G5 (XTTR83)
    Wait:
    loop Wait
    ;; Also: G6 (XTTR83)
    WaitMore:
    loop WaitMore
    pop ds
    popf
    ret
.endproc

;; Sounds the speaker at 896 Hz for some quarter second at a time.
;; In: BL = how many quarter seconds
;; Out: AL = <BoardControl> as it was, AH = the same, BL = 0, CX = 0
;; Also: BEEP (XTTR83)
.proc Beep
    mov al, TIMER2_SQUARE
    out TimerControl, al
    mov ax, $0533                       ; 1,193,182/1,331
    out Timer2, al
    mov al, ah
    out Timer2, al
    in al, BoardControl

    ; Counter 2 to the speaker, for as long as it takes to count CX down BL times.
    mov ah, al
    or al, 3
    out BoardControl, al
    sub cx, cx
    ;; Also: G7 (XTTR83)
    Wait:
    loop Wait
    dec bl
    jnz Wait
    mov al, ah
    out BoardControl, al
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
;; Also: DDS (XTTR83)
.proc SetDataSegment
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
    ret
    .res $FFA6E-*, $FF
.endproc
