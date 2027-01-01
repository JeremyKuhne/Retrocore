; retrocore: style=strict

;; What the startup's tests and the services share: the clock's memory, messages, beeps, waiting, and what follows an
;; interrupt that nothing takes.

.if VERSION >= 2

;; Reads a byte of the clock's memory, with the interrupt that can't be masked held off meanwhile.
;; In: AL = the byte's number, with <NMI_OFF> to hold the interrupt off afterwards too
;; Out: AL = the byte
;; Keeps: AH, FLAGS
;; Also: CMOS_READ (PCAT86)
.proc ReadCmos
    pushf
    rol al, 1                           ; bit 7 to the carry, and back as 1
    stc
    rcr al, 1
    cli
    out CmosAddress, al
    nop
    in al, CmosData
    push ax
    mov al, ClockStatusD*2              ; $0D with the caller's bit 7: leaves the clock at a register that only reads
    rcr al, 1
    out CmosAddress, al
    pop ax
    push cs                             ; not POPF: the first 80286s could let an interrupt in
    call ReturnWithFlags
    ret
.endproc

;; Returns with the flags from the stack.
;; Also: CMOS_POPF (PCAT86)
.proc ReturnWithFlags
    iret
.endproc

;; Writes a byte of the clock's memory, as <ReadCmos> reads one.
;; In: AL = the byte's number, with <NMI_OFF> as for <ReadCmos>, AH = the byte
;; Keeps: AX, FLAGS
;; Also: CMOS_WRITE (PCAT86)
.proc WriteCmos
    pushf
    push ax
    rol al, 1
    stc
    rcr al, 1
    cli
    out CmosAddress, al
    mov al, ah
    out CmosData, al
    mov al, ClockStatusD*2
    rcr al, 1
    out CmosAddress, al
    pop ax
    push cs
    call ReturnWithFlags
    ret
.endproc
.endif

.if VERSION = 3

;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, ES, FLAGS
;; Also: DDS (PCAT86)
.proc SetDataSegment
    cs
    mov ds, [DataSegment-ROM_BASE]
    ret
.endproc
.endif

.if VERSION = 2

;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, ES, FLAGS
;; Also: DDS (PCAT86)
.proc SetDataSegment
    cs
    mov ds, [DataSegment-ROM_BASE]
    ret
.endproc
.endif

.if VERSION >= 2

;; The segment of the BIOS's variables, for <SetDataSegment> to load without a register.
;; Also: DDSDATA (PCAT86)
DataSegment:
    .word BIOS_DATA
.endif

.if VERSION = 1

;; Adds up the bytes of a ROM of 64K.
;; In: DS = the ROM's segment, BX = where to start
;; Out: zero = set when the sum is 0, CX = 0, BX = after the ROM
;; Also: ROM_CHECKSUM (PCAT86)
.proc ChecksumRom
    sub cx, cx
    ; Falls into <ChecksumBytes>.
.endproc

;; Adds up bytes, as <ChecksumRom> does.
;; In: DS:BX = the bytes, CX = their number
;; Out: zero = set when the sum is 0, CX = 0, BX = after them
;; Also: ROM_CHECKSUM_CNT (PCAT86)
.proc ChecksumBytes
    xor al, al
    ;; Also: ROM_L (PCAT86)
    Next:
    add al, [bx]
    inc bx
    loop Next
    or al, al
    ret
.endproc

;; The timer's interrupt in the factory's tests: turns a light on or off, which hangs on bit 6 of <Checkpoint>.
;; Also: BLINK_INT (PCAT86)
.proc BlinkInterrupt
    sti
    push ax
    in al, Checkpoint
    mov ah, al
    not al
    and al, %01000000
    and ah, %10111111
    or al, ah
    out Checkpoint, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop ax
    iret
.endproc

;; Checks the sum of an adapter's ROM, and calls its fourth byte, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM
;; Also: ROM_CHECK (PCAT86)
.proc StartRom
    mov ax, BIOS_DATA
    mov es, ax
    sub ah, ah
    mov al, [bx+2]                      ; its length, in units of 512 bytes
    mov cl, 9
    shl ax, cl
    mov cx, ax
    push cx
    mov cx, 4
    shr ax, cl
    add dx, ax
    pop cx
    call ChecksumBytes
    jz Good
    call RomError
    jmps Done
    nop
    ;; Also: ROM_CHECK_1 (PCAT86)
    Good:
    push dx
    es
    mov word [FarPointer], 3
    es
    mov [FarPointerSegment], ds
    es
    callf [FarPointer]
    pop dx
    ;; Also: ROM_CHECK_END (PCAT86)
    Done:
    ret
.endproc

;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XPC_BYTE (PCAT86)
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
;; Also: XLAT_PR (PCAT86)
.proc PrintDigit
    add al, $90
    daa
    adc al, $40
    daa
    ; Falls into <PrintCharacter>.
.endproc

;; Shows a character on the page that shows, which is page 0 in the tests.
;; In: AL = the character
;; Out: AH = <DisplayMode>, BH = 0
;; Also: PRT_HEX (PCAT86)
.proc PrintCharacter
    mov ah, 14
    mov bh, 0
    int $10
    ret
.endproc

;; Shows a character in protected mode, where interrupt $10 doesn't work: writes it to the memory of all displays that
;; there may be, wherever the display's page starts.
;; In: AL = the character, DI = the place on the screen, from 0
;; Keeps: AX, BX, CX, DX, DI, ES
;; Also: PROT_PRT_HEX (PCAT86)
.proc PrintProtected
    push ds
    push bx
    mov bx, MONOCHROME_SELECTOR
    mov ds, bx
    call PrintAt
    mov bx, COLOR_SELECTOR
    mov ds, bx
    call PrintAt
    mov bx, ENHANCED_SELECTOR
    mov ds, bx
    call PrintAt
    mov bx, ENHANCED_SELECTOR_2
    mov ds, bx
    call PrintAt
    pop bx
    pop ds
    ret
.endproc

;; Writes a character to one display's memory.
;; In: AL = the character, DS = the memory's selector, DI = the place on the screen, from 0
;; Keeps: DI
;; Also: PROT_PRT (PCAT84)
.proc PrintAt
    push di
    rol di, 1
    mov [di], al
    pop di
    ret
.endproc

;; Resets the 80286 by the keyboard's controller. It starts at <PowerOn> again, and <ResumeAfterReset> sees why.
;; Also: PROC_SHUTDOWN (PCAT86)
.proc ResetProcessor
    mov al, RESET_CPU
    out KeyboardController, al
    ;; Also: PROC_S (PCAT86)
    Halt:
    hlt
    jmps Halt
.endproc
.endif

;; Shows a message of an error, and halts if the machine has no diskette drive, as only the factory's machines haven't.
;; In: SI = the message, in the BIOS's segment
;; Out: BP = bits 0 to 13 of the first message's offset, for <WaitForF1>, with bits 14 and 15 as they were, or in the
;;     version of 1984 the last message's offset
;; Also: E_MSG (PCAT86)
.proc ShowError
.if VERSION >= 2
    test bp, $3FFF
    jnz Show
    push si
    and si, $3FFF
    or bp, si
    pop si
    ;; Also: E_MSG1 (PCAT86)
    Show:
.else
    mov bp, si                          ; not 0
.endif
    call PrintMessage
    push ds
    call SetDataSegment
.if VERSION >= 2
    test byte [Equipment], 1
    jz HaltFactoryTest
    pop ds
    ret
.else
    mov al, [Equipment]
    and al, 1
    jnz HaltFactoryTest::Done
.endif
; Falls into <HaltFactoryTest>.
.endproc

;; Halts, with <FactoryErrors> at the port for the lights.
;; Also: MFG_HALT (PCAT86)
.proc HaltFactoryTest
    cli
    mov al, [FactoryErrors]
    out Checkpoint, al
    hlt
.if VERSION >= 2
    jmps HaltFactoryTest
.else
    ;; Also: NOT_ON (PCAT84)
    Done:
    pop ds
    ret
.endif
.endproc

;; Shows a message, up to its <LINE_FEED>.
;; In: SI = the message, in the BIOS's segment
;; Also: P_MSG (PCAT86)
.proc PrintMessage
.if VERSION = 1
    Next:
.endif
    cs
    mov al, [si]
    inc si
    push ax
    call PrintCharacter
    pop ax
.if VERSION >= 2
    cmp al, LINE_FEED
    jne PrintMessage
.else
    cmp al, 10
    jne Next
.endif
    ret
.endproc

;; Beeps to tell of a fault, or that the startup's tests are over.
;; In: DH = the number of long beeps, DL = the number of short ones
;; Keeps: DS, FLAGS
;; Also: ERR_BEEP (PCAT86)
.proc ErrorBeeps
    pushf
    cli
.if VERSION = 1
    push ds
    call SetDataSegment
.endif
    or dh, dh
    jz ShortBeep
    ;; Also: G1 (PCAT86)
    LongBeep:
.if VERSION >= 2
    mov bl, 112                         ; 1.75 seconds of 932 Hz
    mov cx, 1280
    call Beep
    mov cx, 49715                       ; three quarters of a second
    call WaitForRefreshes
.else
    mov bl, 6
    call Beep
    WaitAfterLong:
    loop WaitAfterLong
.endif
    dec dh
    jnz LongBeep
.if VERSION >= 2
    push ds
    call SetDataSegment
    cmp byte [BoardJumpers], 1          ; never 1, as the bits of <BoardJumpers> are higher ones
    pop ds
    je HaltFactoryTest
.else
    cmp byte [BoardJumpers], 1
    jne ShortBeep
    jmps HaltFactoryTest
.endif
    ShortBeep:
.if VERSION >= 2
    mov bl, 18                          ; 0.3 seconds of 988 Hz
    mov cx, 1208
    call Beep
    mov cx, 33144                       ; half a second
    call WaitForRefreshes
.else
    mov bl, 1
    call Beep
    ;; Also: G4 (PCAT86)
    WaitAfterShort:
    loop WaitAfterShort
.endif
    dec dl
    jnz ShortBeep
.if VERSION >= 2
    mov cx, 33144
    call WaitForRefreshes
.else
    ;; Also: G5 (PCAT86)
    Wait:
    loop Wait
    WaitMore:
    loop WaitMore
    pop ds
.endif
    popf
    ret
.endproc

;; Sounds the speaker for a time.
;; In: BL = how many times 1/64 second, CX = what divides the timer's 1,193,182 Hz. In the version of 1984 BL counts
;;     rounds of 65,536 loops, and the tone is always the same
;; Out: BL = 0, CX = 0, AX = changed
;; Also: BEEP (PCAT86)
.proc Beep
.if VERSION >= 2
    pushf
    cli
.endif
    mov al, %10110110
    out TimerControl, al
    jmps *+2
.if VERSION >= 2
    mov al, cl
.else
    mov ax, $0533
.endif
    out Timer2, al
    jmps *+2
.if VERSION >= 2
    mov al, ch
.else
    mov al, ah
.endif
    out Timer2, al
    in al, BoardControl
    mov ah, al
.if VERSION >= 2
    or al, TIMER2_GATE+SPEAKER_ON
    out BoardControl, al
    popf
.else
    jmps *+2
    or al, 3
    out BoardControl, al
    sub cx, cx
.endif
    Wait:
.if VERSION >= 2
    mov cx, 1035                        ; 1/64 second
    call WaitForRefreshes
.else
    loop Wait
.endif
    dec bl
    jnz Wait
.if VERSION >= 2
    pushf
    cli
    in al, BoardControl                 ; off, and nothing else changed
    or al, <(~(TIMER2_GATE+SPEAKER_ON))
    and ah, al
    mov al, ah
    and al, <(~(TIMER2_GATE+SPEAKER_ON))
    out BoardControl, al
    popf
    mov cx, 1035                        ; and 1/64 second of silence
    call WaitForRefreshes
    pushf
    cli
    in al, BoardControl                 ; the two bits as they were
    and al, TIMER2_GATE+SPEAKER_ON
    or al, ah
    out BoardControl, al
    popf
.else
    mov al, ah
    out BoardControl, al
.endif
    ret
.endproc

.if VERSION >= 2

;; Waits for a time, measured by the memory's refresh.
;; In: CX = how many times 15.09 microseconds, or 0 for 65,536, which is a second
;; Out: CX = 0
;; Keeps: AX
;; Also: WAITF (PCAT86)
.proc WaitForRefreshes
    push ax
    ;; Also: WAITF1 (PCAT86)
    Wait:
    in al, BoardControl
    and al, REFRESH_TOGGLE
    cmp al, ah
    je Wait
    mov ah, al                          ; the bit has turned
    loop Wait
    pop ax
    ret
.endproc

;; Keeps that the settings aren't what the machine has, for error 162.
;; Out: BP = bit 14 set
;; Keeps: AX
;; Also: CONFIG_BAD (PCAT86)
.proc MarkBadSettings
    push ax
    mov ax, BOTH*(CmosDiagnostics+NMI_OFF)
    call ReadCmos
    or al, CMOS_BAD_SETTINGS
    xchg ah, al
    call WriteCmos
    pop ax
    or bp, $4000
    ret
.endproc

;; Shows a byte as two hexadecimal digits.
;; In: AL = the byte
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XPC_BYTE (PCAT86)
.proc PrintByte
    push ax
    shr al, 4
    call PrintDigit
    pop ax
    and al, $0F
    ; Falls into <PrintDigit>.
.endproc

;; Shows a hexadecimal digit.
;; In: AL = the digit, 0 to 15
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XLAT_PR (PCAT86)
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
;; Also: PRT_HEX (PCAT86)
.proc PrintCharacter
    mov ah, $0E
    mov bh, 0
    int $10
    ret
.endproc
.endif

.if VERSION = 3

;; Shows a segment's address, as `xxxx0 `.
;; In: DX = the segment
;; Also: PRT_SEG (PCAT86)
.proc PrintSegment
    mov al, dh
    call PrintByte
    mov al, dl
    call PrintByte
    mov al, '0'
    call PrintCharacter
    mov al, ' '
    call PrintCharacter
    ret
.endproc
.endif

.if VERSION = 2

;; Shows a segment's address, as `xxxx0 `.
;; In: DX = the segment
;; Also: PRT_SEG (PCAT86)
.proc PrintSegment
    mov al, dh
    call PrintByte
    mov al, dl
    call PrintByte
    mov al, '0'
    call PrintCharacter
    mov al, ' '
    call PrintCharacter
    ret
.endproc
.endif

.if VERSION >= 2

;; Shows a character in protected mode, where interrupt $10 doesn't work: writes it to the memory of all displays that
;; there may be, wherever the display's page starts.
;; In: AL = the character, DI = the place on the screen, from 0
;; Keeps: AX, BX, CX, DX, DI, ES
;; Also: PROT_PRT_HEX (PCAT86)
.proc PrintProtected
    push es
    push di
    shl di, 1                           ; two bytes for each place
    push 32
    pop es
    stosb
    dec di
    push 48
    pop es
    stosb
    dec di
    push 56
    pop es
    stosb
    dec di
    push 40
    pop es
    push bx
    push dx
    push cx

    ; The color adapter shows snow if its memory is used at a wrong time.
    xor cx, cx
    mov dx, ColorStatus
    xchg ax, bx
    ;; Also: PROT_S (PCAT86)
    WaitForRetrace:
    in al, dx
    test al, RETRACE+NO_SNOW
    loope WaitForRetrace                ; until a retrace, and at most 65,536 times
    xchg ax, bx
    stosb
    pop cx
    pop dx
    pop bx
    pop di
    pop es
    ret
.endproc

;; Adds up the bytes of a ROM of 64K.
;; In: DS = the ROM's segment, BX = where to start
;; Out: zero = set when the sum is 0, CX = 0, BX = after the ROM
;; Also: ROM_CHECKSUM (PCAT86)
.proc ChecksumRom
    sub cx, cx
    ; Falls into <ChecksumBytes>.
.endproc

;; Adds up bytes, as <ChecksumRom> does.
;; In: DS:BX = the bytes, CX = their number
;; Out: zero = set when the sum is 0, CX = 0, BX = after them
;; Also: ROM_CHECKSUM_CNT (PCAT86)
.proc ChecksumBytes
    xor al, al
    ;; Also: ROM_L (PCAT86)
    Next:
    add al, [bx]
    inc bx
    loop Next
    or al, al
    ret
.endproc

;; Checks the sum of an adapter's ROM, and calls its fourth byte, which is after its two marks and its length.
;; In: DS = the ROM's segment, DX = the same, BX = 0
;; Out: DX = the segment after the ROM
;; Also: ROM_CHECK (PCAT86)
.proc StartRom
    mov ax, BIOS_DATA
    mov es, ax
    sub ah, ah
    mov al, [bx+2]                      ; its length, in units of 512 bytes
    shl ax, 9
    mov cx, ax
    shr ax, 4                           ; in paragraphs of 16 bytes
    add dx, ax
    call ChecksumBytes
    jz Good
    call RomError
    jmps Done
    ;; Also: ROM_CHECK_1 (PCAT86)
    Good:
    push dx
    es
    mov word [FarPointer], 3
    es
    mov [FarPointerSegment], ds
    es
    callf [FarPointer]
    pop dx
    ;; Also: ROM_CHECK_END (PCAT86)
    Done:
    ret
.endproc
.endif

;; Has the keyboard test itself, and reads what it answers.
;; Out: BL = the scan code, <KEYBOARD_WELL> from one that is well, but nothing of use if the keyboard didn't acknowledge
;;     the reset, CX = 0 if none came
;; Also: KBD_RESET (PCAT86)
.proc ResetKeyboard
    mov al, $FF                         ; a reset
    call SendToKeyboard
    jcxz Done
    cmp al, KEYBOARD_ACKNOWLEDGES
    jnz Done                            ; it didn't take the command
    mov al, $FD                         ; the keyboard's interrupt, which <UnexpectedInterrupt> takes
    out InterruptMask, al
    mov byte [StrayInterrupt], 0
    sti
    mov bl, 10*WAIT_SCALE               ; times 65,536 loops
    sub cx, cx
    ;; Also: G11 (PCAT86)
    Wait:
    test byte [StrayInterrupt], 2
    jnz Read
    loop Wait
    dec bl
    jnz Wait
    Read:
    in al, KeyboardData
    mov bl, al
    Done:
    ret
.endproc

.if VERSION >= 2

;; The timer's interrupt in the factory's tests: turns a light on or off, which hangs on bit 6 of <Checkpoint>.
;; Also: BLINK_INT (PCAT86)
.proc BlinkInterrupt
    sti
    push ax
    in al, Checkpoint
    xor al, %01000000
    out Checkpoint, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop ax
    iret
.endproc

;; Sets the timer's ticks since midnight by the clock, unless the clock doesn't go. A time that can't be is error 163.
;; Only version 3 leaves it when the settings say that the clock has no good time: version 2 tests them, and then loses
;; the flag.
;; Also: SET_TOD (PCAT86)
.proc SetTimeOfDay
    pusha
    push ds
    call SetDataSegment
    sub ax, ax
    mov [MidnightPassed], al
    mov [Ticks], ax
    mov [TicksHigh], ax
    mov al, CmosDiagnostics+NMI_OFF
    call ReadCmos
    and al, CMOS_POWER_LOST+CMOS_BAD_SUM+CMOS_BAD_TIME ; the clock has no good time
.endif
.if VERSION = 3
    jnz Done
    sub cx, cx
.endif
.if VERSION = 2
    sub cx, cx
    jnz Done
.endif
.if ANY_SPEED
    mov bl, WAIT_SCALE                  ; times 65,536 reads, over a second
.endif
.if VERSION >= 2
    ; The time stands still just after an update.
    ;; Also: UIP (PCAT86)
    WaitForUpdate:
    mov al, ClockStatusA+NMI_OFF
    call ReadCmos
    test al, $80
    loope WaitForUpdate
.if ANY_SPEED
    jnz UpdateBegan
    dec bl
    jnz WaitForUpdate
    jmps Done
    UpdateBegan:
.else
    jcxz Done
.endif
.endif
.if VERSION = 3
    sub cx, cx
.endif
.if VERSION >= 2
    ;; Also: UIPOFF (PCAT86)
    WaitForEnd:
    mov al, ClockStatusA+NMI_OFF
    call ReadCmos
    test al, $80
    loopne WaitForEnd
    jcxz Done
    mov al, ClockSeconds+NMI_OFF
    call ReadCmos
    cmp al, $59                         ; a second that is too high
    ja ReportBadTime
    call DecimalToBinary

    ; The ticks of the seconds: 18 a second, and a quarter more, for 18.2.
    mov cx, ax
    shr cx, 2
    mov bl, $12
    mul bl
    add cx, ax
    mov al, ClockMinutes+NMI_OFF
    call ReadCmos
    cmp al, $59
    ja ReportBadTime

    ; The minutes: 1,092 ticks each, and half a tick.
    call DecimalToBinary
    push ax
    shr ax, 1
    add cx, ax
    pop ax
    mov bx, $0444
    mul bx
    add cx, ax
    mov al, ClockHours+NMI_OFF
    call ReadCmos
    cmp al, $23
    ja ReportBadTime

    ; The hours: 65,543 ticks each, which is one word's 65,536 and 7.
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
    mov ax, BOTH*(CmosDiagnostics+NMI_OFF)
    call ReadCmos
    or al, CMOS_BAD_TIME
    xchg al, ah
    call WriteCmos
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

.if VERSION = 1

;; Points DS at the BIOS's variables.
;; Out: DS = <BIOS_DATA>
;; Keeps: AX, BX, CX, DX, SI, DI, ES, FLAGS
;; Also: DDS (PCAT86)
.proc SetDataSegment
    push ax
    mov ax, BIOS_DATA
    mov ds, ax
    pop ax
    ret
.endproc
.endif

;; An interrupt that nothing takes: keeps which it was, and holds it off from now on if a device raised it. The tests
;; see by it that an interrupt came.
;; Keeps: AX, BX, DS
;; Also: D11 (PCAT86)
.proc UnexpectedInterrupt
.if VERSION = 1
    push ds
    push dx
.endif
    push ax
    push bx
.if VERSION = 1
    call SetDataSegment
.endif
    mov al, $0B                         ; ask the first controller which interrupts it has begun
    out InterruptControl, al
    jmps *+2
.if VERSION = 1
    nop
.endif
    in al, InterruptControl
    mov ah, al
    or al, ah
    jnz FromDevice                      ; one of them
    mov ah, $FF                         ; none: a program's, or an exception
    jmps KeepIt
    ;; Also: HW_INT (PCAT86)
    FromDevice:
    mov al, $0B                         ; the same for the second
    out SecondInterruptControl, al
    jmps *+2
    in al, SecondInterruptControl
    mov bh, al
    or bh, bh
    jz FromFirst
    in al, SecondInterruptMask
    or al, bh                           ; off from now on
    jmps *+2
    out SecondInterruptMask, al
    mov al, END_OF_INTERRUPT
    jmps *+2
    out SecondInterruptControl, al
.if VERSION >= 2
    jmps EndFirst
.endif
    ;; Also: NOT_SEC (PCAT86)
    FromFirst:
    in al, InterruptMask
    jmps *+2
.if VERSION >= 2
    and ah, $FB                         ; but not the second controller's
.endif
    or al, ah
    out InterruptMask, al
.if VERSION >= 2
    jmps EndFirst
    ;; Also: IS_SEC (PCAT86)
    EndFirst:
.else
    jmps *+2
.endif
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    ;; Also: SET_INTR_FLAG (PCAT86)
    KeepIt:
.if VERSION >= 2
    pop bx
    push ds
    call SetDataSegment
    mov [StrayInterrupt], ah
    pop ds
    pop ax
.else
    mov [StrayInterrupt], ah
    pop bx
    pop ax
    pop dx
    pop ds
.endif
    ;; Also: DUMMY_RETURN_1 (PCAT86)
    Return:
    iret
.endproc

.if VERSION = 1

;; Interrupt $75, from the 80287: goes on as interrupt 2, which was the 8087's on a PC.
;; Keeps: AX
;; Also: INT_287 (PCAT86)
.proc MathInterrupt
    push ax
    xor al, al                          ; lets the 80287 go on
    out MathClear, al
    mov al, END_OF_INTERRUPT
    out SecondInterruptControl, al
    out InterruptControl, al
    pop ax
    int 2
    iret
.endproc
.endif

;; Interrupt $71, on the pin that was number 2 of the PC's only controller: ends the second controller's part, and goes
;; on as that interrupt, $0A.
;; Keeps: AX
;; Also: RE_DIRECT (PCAT86)
.proc RedirectInterrupt
    push ax
    mov al, END_OF_INTERRUPT
    out SecondInterruptControl, al
    pop ax
    int $0A
    iret
.endproc

.if VERSION >= 2

;; Interrupt $75, from the 80287: goes on as interrupt 2, which was the 8087's on a PC.
;; Keeps: AX
;; Also: INT_287 (PCAT86)
.proc MathInterrupt
    push ax
    xor al, al                          ; lets the 80287 go on
    out MathClear, al
    mov al, END_OF_INTERRUPT
    out SecondInterruptControl, al
    out InterruptControl, al
    pop ax
    int 2
    iret
.endproc

;; Resets the 80286 by the keyboard's controller. It starts at <PowerOn> again, and <ResumeAfterReset> sees why.
;; Also: PROC_SHUTDOWN (PCAT86)
.proc ResetProcessor
    mov al, RESET_CPU
    out KeyboardController, al
    ;; Also: PROC_S (PCAT86)
    Halt:
    hlt
    jmps Halt
.endproc
.endif

.if VERSION = 1

;; Shows a segment's address, as `xxxx0 `.
;; In: DX = the segment
;; Also: PRT_SEG (PCAT86)
.proc PrintSegment
    mov al, dh
    call PrintByte
    mov al, dl
    call PrintByte
    mov al, '0'
    call PrintCharacter
    mov al, ' '
    call PrintCharacter
    ret
.endproc
.endif
