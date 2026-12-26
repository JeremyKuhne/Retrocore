; retrocore: style=strict

;; What the startup's tests share, and starting the system from a diskette.

;; Beeps to tell of a fault, or that the startup's tests are over. In the factory's tests, long beeps go on for
;; ever, and the light that blinks stops.
;; In: DH = the number of long beeps, DL = the number of short ones
;; Keeps: DS
;; Also: ERR_BEEP (PCTR83)
.proc ErrorBeeps
    pushf
    cli
    push ds
.if VERSION = 3
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    or dh, dh
    jz ShortBeep
    LongBeep:
    mov bl, 6
    call Beep
    WaitAfterLong:
    loop WaitAfterLong
    dec dh
    jnz LongBeep
    cmp byte [FactoryTest], 1
    jne ShortBeep
    mov al, $CD                         ; the light off
    out BoardControl, al
    jmps LongBeep                       ; DH is 0, and goes round again
    ShortBeep:
    mov bl, 1
    call Beep
    WaitAfterShort:
    loop WaitAfterShort
    dec dl
    jnz ShortBeep
    Wait:
    loop Wait
    WaitMore:
    loop WaitMore
    pop ds
    popf
    ret
.endproc

;; Sounds the speaker at 896 Hz for some quarter second at a time.
;; In: BL = how many quarter seconds
;; Out: AL = <BoardControl> as it was, AH = the same, BL = 0, CX = 0
;; Also: BEEP (PCTR83)
.proc Beep
    mov al, %10110110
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
    Wait:
    loop Wait
    dec bl
    jnz Wait
    mov al, ah
    out BoardControl, al
    ret
.endproc

.if VERSION = 3

;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0, CL = 4
;; Also: XPC_BYTE (PCTR83)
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
;; Also: XLAT_PR (PCTR83)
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
;; Also: PRT_HEX (PCTR83)
.proc PrintCharacter
    mov ah, 14
    mov bh, 0
    int $10
    ret
.endproc

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (PCTR83)
PossiblePrinters:
    .word $03BC
    .word $0378
    .word $0278
PossiblePrintersEnd:
.endif

;; Resets the keyboard, and reads what it answers.
;; Out: BL = the scan code, $AA from a keyboard that is well, CX = 0 if none came
;; Also: KBD_RESET (PCTR83)
.proc ResetKeyboard
    mov al, $0C                         ; its clock low
    out BoardControl, al
    mov cx, 10582                       ; 38 milliseconds, of which it needs 20
    Hold:
    loop Hold
    mov al, $CC
    out BoardControl, al
    ; Falls into <ReadScanCode>.
.endproc

;; Waits up to a third of a second for a scan code, with only the keyboard's interrupt on.
;; Out: BL = the scan code, CX = 0 if none came
;; Also: SP_TEST (PCTR83)
.proc ReadScanCode
    mov al, $4C                         ; its clock high, and its data let through
    out BoardControl, al
    mov al, $FD
    out InterruptMask, al
    sti                                 ; interrupts on, for <UnexpectedInterrupt> to set AH
    mov ah, 0
    sub cx, cx
    Wait:
    test ah, $FF
    jnz Read
    loop Wait
    Read:
    in al, KeyboardData
    mov bl, al
    mov al, $CC                         ; clear it for the next
    out BoardControl, al
    ret
.endproc

;; The timer's interrupt in the factory's tests: turns a light that hangs on the keyboard's clock on or off. In the 1981
;; versions it only goes on for a moment.
;; Also: BLINK_INT (PCTR83)
.proc BlinkInterrupt
    sti
.if VERSION <= 2
    push cx
.endif
    push ax
    in al, BoardControl
.if VERSION = 3
    mov ah, al
    not al
    and al, %01000000
    and ah, %10111111
    or al, ah
.else
    ; On, and off again after a quarter second.
    and al, $BF
    out BoardControl, al
    sub cx, cx
    Wait:
    loop Wait
    or al, $40
.endif
    out BoardControl, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop ax
.if VERSION <= 2
    pop cx
.endif
    iret
.endproc

.if VERSION = 3

;; Checks the sum of an adapter's ROM, and calls its first instruction, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM
;; Also: ROM_CHECK (PCTR83)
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
    mov cl, 4
    shr ax, cl
    add dx, ax
    pop cx
    call ChecksumBytes
    jz Good
    call RomError
    jmps Done
    ;; Also: ROM_CHECK_1 (PCTR83)
    Good:
    push dx

    ; The call takes its address from memory, over <PrintScreenState>, which nothing uses yet.
    es
    mov word [$0100], 3
    es
    mov [$0102], ds
    es
    callf [$0100]
    pop dx
    ;; Also: ROM_CHECK_END (PCTR83)
    Done:
    ret
.endproc
.endif

;; Shows a message, up to its <LINE_FEED>. In the factory's tests it beeps instead. The 1981 versions take the message's
;; length, and end the line themselves.
;; In: SI = the message, in the BIOS's segment, CX = its length, in the 1981 versions
;; Out: DS = <BIOS_DATA>
;; Also: P_MSG (PCTR83)
.proc PrintMessage
.if VERSION = 3
    call SetDataSegment
.else
    mov ax, BIOS_DATA
    mov ds, ax
.endif
    cmp byte [FactoryTest], 1
    jne NextCharacter
    mov dh, 1                           ; long beeps without end, as <ErrorBeeps> does in those tests
    jmp ErrorBeeps
    NextCharacter:
    cs
    mov al, [si]
    inc si
.if VERSION = 3
    push ax
    call PrintCharacter
    pop ax
    cmp al, 10
    jne NextCharacter
.else
    mov bh, 0
    mov ah, 14
    int $10
    loop NextCharacter
    mov ax, $0E0D
    int $10
    mov ax, $0E0A
    int $10
.endif
    ret
.endproc

.if VERSION = 3

;; What follows the segment of a ROM whose sum is wrong.
;; Also: F3A (PCTR83)
RomMessage:
    .byte " ROM", CARRIAGE_RETURN, LINE_FEED

;; The hardware's interrupts that no service takes.
;; Keeps: AX
;; Also: D_EOI (PCTR83)
.proc EndInterrupt
    push ax
    mov al, $20
    out InterruptControl, al
    pop ax
    iret
.endproc

;; Runs the diskette's first sector.
;; Also: H4 (PCTR83)
.proc StartBootSector
    jmpf 0:BootSector
    .res $FE6F2-*, $FF
.endproc
.endif

;; Interrupt $19: starts the system. Reads the first sector of drive 0's diskette to <BootSector>, and runs it. Without
;; drives, or after four tries, it is Cassette BASIC that starts.
;; Also: BOOT_STRAP (PCTR83)
.proc BootServices
    sti
.if VERSION = 3
    ; The diskette services take their table from its vector.
    sub ax, ax
    mov ds, ax
    mov word [DisketteTableVector], DisketteTable-ROM_BASE
    mov [DisketteTableVector+2], cs
    mov ax, [BIOS_DATA*16+Equipment]
.else
    mov ax, BIOS_DATA
    mov ds, ax
    mov ax, [Equipment]
.endif
    test al, 1
    jz StartBasic
    mov cx, 4                           ; tries
    Try:
    push cx
    mov ah, 0
    int $13
    jc Check
.if VERSION = 3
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

.if VERSION <= 2

;; Runs the diskette's first sector.
;; Also: H4 (PCTR83)
.proc StartBootSector
    jmpf 0:BootSector
.endproc
.endif
