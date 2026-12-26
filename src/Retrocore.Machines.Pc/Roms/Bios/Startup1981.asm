; retrocore: style=strict

;; Starting an IBM PC, in the BIOS of April 24 and of October 19, 1981: the tests of the board, and what the services
;; need set up.

;; The ROM's part number and the copyright.
Copyright:
.if VERSION = 2
    .byte "5700671 COPR. IBM 1981"
.else
    .byte "5700051 COPR. IBM 1981"
.endif

;; Where <ChecksumRom> returns to in <TestRom>, before there is memory for a stack.
;; Also: C1 (PCTR81)
ChecksumReturn:
    .word TestDma-ROM_BASE

;; Where <TestMemory16K> returns to in <EndMemoryTest>, whose test may not use the stack that it tests.
;; Also: C2 (PCTR81)
ClearReturn:
    .word EndMemoryTest-ROM_BASE

;; Tests 16K of memory: fills it, and goes over it five times, down and up by turns, reading what the last pass wrote
;; and writing something else. The bytes are $FF, $55, $AA, 1 and at last 0.
;; In: DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error
;; Also: STGTST (PCTR81)
.proc TestMemory16K
    mov cx, $4000
    ; Falls into <TestMemory>.
.endproc

;; Tests memory, as <TestMemory16K> does.
;; In: CX = the number of bytes, DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error; the direction is down when
;;     it is good
;; Also: STGTST_CNT (PCTR81)
.proc TestMemory
    cld
    mov bx, cx
    mov ax, $FFFF                       ; AH = what to read next; AL = the same, to fill with
    mov dx, $AA55                       ; DL and DH = what to write next, and after that
    sub di, di
    rep
    stosb

    ; The last byte, and down from there.
    PassDown:
    dec di
    std
    Pass:
    mov si, di
    mov cx, bx
    NextByte:
    lodsb
    xor al, ah                          ; the byte's wrong bits
    jne Done
    in al, BoardStatus
    and al, $C0                         ; the parity errors
    mov al, 0
    jnz Done
    cmp ah, 0                           ; the last pass only reads
    je Written
    mov al, dl
    stosb
    Written:
    loop NextByte
    cmp ah, 0
    je Done                             ; 0s were read, which ends the test

    ; The byte just written is the one to read next. The pass that ends below 0 goes up again, and one that ends above
    ; the memory goes down.
    mov ah, al
    xchg dh, dl
    cld
    inc di
    jz Pass
    dec di
    mov dx, 1                           ; 1 to write, then 0
    jmps PassDown
    Done:
    ret
.endproc

;; Starts the machine: the 8088 comes here from <PowerOn>, and Ctrl, Alt and Del from <KeyboardInterrupt>. There is no
;; stack yet. A fault that a test finds before the display and the speaker work halts the machine.
;;
;; This part tests the flags and the registers.
;; Also: START (PCTR81), RESET (PCTR81)
.proc TestProcessor
    cli

    ; Set the sign, zero, auxiliary carry, parity and carry flags, and see that each is.
    mov ah, $D5
    sahf
    jnc Halt
    jnz Halt
    jnp Halt
    jns Halt
    lahf

    ; The auxiliary carry has no jump of its own.
    mov cl, 5
    shr ah, cl
    jnc Halt

    ; Then overflow: twice $40 is too much for a signed byte.
    mov al, $40
    shl al, 1
    jno Halt

    ; And all of them off.
    xor ah, ah
    sahf
    jc Halt
    jz Halt
    js Halt
    jp Halt
    lahf
    mov cl, 5
    shr ah, cl
    jc Halt
    shl ah, 1
    jo Halt

    ; Pass all ones through every register, then all zeros. CS is left out.
    mov ax, $FFFF
    stc
    WriteRegisters:
    mov ds, ax
    mov bx, ds
    mov es, bx
    mov cx, es
    mov ss, cx
    mov dx, ss
    mov sp, dx
    mov bp, sp
    mov si, bp
    mov di, si
    jnc CheckZeros                      ; the second time round
    xor ax, di                          ; ones came through, so AX = 0
    jnz Halt
    clc
    jnc WriteRegisters
    CheckZeros:
    or ax, di                           ; AX and DI are both 0
    jz TestRom
    ;; Also: ERR01 (PCTR81)
    Halt:
    hlt
.endproc

;; Turns off what might disturb the tests, and adds up this ROM's bytes.
;; Also: C10 (PCTR81)
.proc TestRom
    ; The parity checks' interrupt, and the display adapters.
    mov al, 0
    out NmiMask, al
    out DmaPage1, al
    mov al, $99                         ; A and C in, and B out
    out BoardModes, al
    mov al, $FC                         ; no parity checks, and the motor off
    out BoardControl, al
    sub al, al
    mov dx, ColorMode
    out dx, al
    inc al                              ; the monochrome adapter's high resolution bit stays on
    mov dx, MonochromeMode
    out dx, al

    ; The checksum's return address is in this ROM, as there is no memory for a stack yet.
    mov ax, BIOS_SEGMENT
    mov ss, ax
    mov bx, $E000
    mov sp, ChecksumReturn-ROM_BASE
    jmp ChecksumRom
.endproc

;; Tests the timer's counter 1 and the DMA controller, and starts the refresh of the memory, which takes both.
;; Also: C11 (PCTR81)
.proc TestDma
    jne TestProcessor::Halt
    mov al, 4                           ; the DMA controller off
    out DmaCommand, al

    ; Counter 1 counts down from 256: each of its bits has to be 1 at some time.
    mov al, $54
    out TimerControl, al
    sub cx, cx
    mov bl, cl
    mov al, cl
    out Timer1, al
    WaitForOnes:
    mov al, $40
    out TimerControl, al
.if VERSION = 1
    in al, Timer1
    or bl, al
.endif
    cmp bl, $FF                         ; every bit has been
    je AllOnes
.if VERSION = 2
    in al, Timer1
    or bl, al
.endif
    loop WaitForOnes
    jmps TestProcessor::Halt

    ; And then each has to be 0.
    AllOnes:
    mov al, bl
    sub cx, cx
    out Timer1, al
    WaitForZeros:
    mov al, $40
    out TimerControl, al
.if VERSION = 2
    nop
    nop
.endif
    in al, Timer1
    and bl, al
    jz TestRegisters
    loop WaitForZeros
    jmps TestProcessor::Halt
.if VERSION = 2
    nop
    nop
.endif
    TestRegisters:
.if VERSION = 1
    mov al, $54
    out TimerControl, al
.endif

    ; Ask for a refresh every 15 microseconds.
    mov al, 18                          ; 18/1,193,182 of a second
    out Timer1, al
    out DmaReset, al

    ; Write ones to the addresses and counts of all four channels, and read them back. Zeros were to follow, but NOT
    ; sets no flags, so the jump back to <NextPattern> is never taken.
    mov al, $FF
    NextPattern:
    mov bl, al
    mov bh, al
    mov cx, 8
    mov dx, DmaAddress0
    NextRegister:
    out dx, al                          ; the low byte
    out dx, al                          ; the high byte
    mov ax, $0101
    in al, dx
    mov ah, al
    in al, dx
    cmp bx, ax
    je RegisterGood
    jmp TestProcessor::Halt
    RegisterGood:
    inc dx
    loop NextRegister
    not al
    jz NextPattern

    ; Channel 0 reads 64K without end, one byte for each of the timer's requests. That refreshes the memory.
    mov al, $FF
    out DmaCount0, al
    out DmaCount0, al
    mov al, $58                         ; channel 0, one read at a time, starting over at its end
    out DmaMode, al
    mov al, 0                           ; the controller on
    out DmaCommand, al
    out DmaMask, al                     ; channel 0 on
    mov al, $41                         ; the other channels move one byte at a time too
    out DmaMode, al
    mov al, $42
    out DmaMode, al
    mov al, $43
    out DmaMode, al
    ; Falls into <ClearMemory>.
.endproc

;; Clears the board's memory, and then the memory on the expansion bus, whose parity bits are random until then.
.proc ClearMemory
    mov ax, BIOS_DATA
    mov ds, ax
    mov bx, [RestartFlag]               ; kept, as it is cleared with the rest
    sub ax, ax
    mov es, ax
    mov ds, ax
    sub di, di

    ; Bits 2 and 3 of the switches have the board's memory: 16K, 32K, 48K or 64K.
    in al, KeyboardData
    and al, $0C
    add al, 4
    mov cl, 12
    shl ax, cl                          ; 64K makes this 0, and the loop then goes round 65,536 times
    mov cx, ax
    mov ah, al                          ; AL and AH are both 0
    cld
    ClearByte:
    stosb
    loop ClearByte

    ; The memory on the bus is in four switches, in blocks of 32K.
    in al, BoardStatus
    and al, $0F
    jz StartInterrupts
    mov dx, $1000
    mov ah, al
    mov al, 0
    ClearBlock:
    mov es, dx
    mov cx, $8000
    sub di, di
    rep
    stosb
    add dx, $0800
    dec ah
    jnz ClearBlock
    ; Falls into <StartInterrupts>.
.endproc

;; Sets up the interrupt controller. Unless this is a warm start, it then runs the program that the factory's test
;; device sends, if the keyboard's plug has that, and tests the first 16K of memory.
;; Also: C21 (PCTR81)
.proc StartInterrupts
    ; One controller, whose interrupts are edges, and are 8 to 15 for the 8088.
    mov al, $13
    out InterruptControl, al
    mov al, 8
    out InterruptMask, al
    mov al, 9
    out InterruptMask, al
    sub ax, ax
    mov es, ax
    mov si, BIOS_DATA
    mov ds, si
    mov [RestartFlag], bx
    cmp word [RestartFlag], WARM_START
    je SetStack
    mov ds, ax

    ; A factory's test device answers the keyboard's reset with $65, and then sends 255 bytes, which go from address 0.
    ; The stack is at the end of the first 16K meanwhile.
    mov sp, $3FF0
    mov ss, ax
    mov di, ax
    mov bx, $0024
    mov word [bx], UnexpectedInterrupt-ROM_BASE
    inc bx
    inc bx
    mov [bx], cs
    call ResetKeyboard
    cmp bl, $65                         ; BL = the first scan code
    jnz TestFirst16K
    mov dl, 255
    NextProgramByte:
    call ReadScanCode
    mov al, bl
    stosb
    dec dl
    jnz NextProgramByte
    int $3E                             ; the program's own vector
    TestFirst16K:
    push cs                             ; the return address is in this ROM
    pop ss
    cli
    mov sp, ClearReturn-ROM_BASE        ; <TestMemory16K> returns to <EndMemoryTest>
    jmp TestMemory16K
.endproc

;; Halts when the first 16K of memory is bad.
;; Also: C24 (PCTR81)
.proc EndMemoryTest
    je SetStack
    jmp TestProcessor::Halt
.endproc

;; Sets up a stack, and the vector for parity errors.
;; In: ES = 0
;; Also: C25 (PCTR81)
.proc SetStack
    mov ax, STARTUP_STACK
    mov ss, ax
    mov sp, STARTUP_STACK_TOP
    es
    mov word [NmiVector], NmiInterrupt-ROM_BASE
    es
    mov word [NmiVector+2], BIOS_SEGMENT
    jmp TestInterrupts
.endproc

;; Adds up the bytes of a ROM of 8K.
;; In: BX = its offset in the BIOS's segment
;; Out: zero = set when the sum is 0, AL = the sum, BX = the byte after it, CX = 0
;; Also: ROS_CHECKSUM (PCTR81)
.proc ChecksumRom
    mov cx, 8192
    xor al, al
    NextByte:
    cs
    add al, [bx]
    inc bx
    loop NextByte
    or al, al
    ret
.endproc

;; A parity error in the memory on the expansion bus.
;; Also: D1 (PCTR81)
ExpansionParityMessage:
    .byte "PARITY CHECK 2"

;; A parity error in the board's memory.
;; Also: D2 (PCTR81)
BoardParityMessage:
    .byte "PARITY CHECK 1"

;; Tests the interrupt controller, with the vectors of its eight interrupts at <UnexpectedInterrupt>.
;; Also: TST6 (PCTR81)
.proc TestInterrupts
    sub ax, ax
    mov es, ax
    es
    mov word [PrintScreenVector], PrintScreen-ROM_BASE
    es
    mov word [PrintScreenVector+2], BIOS_SEGMENT
    cli

    ; The mask has to hold zeros and ones.
    mov al, 0
    out InterruptMask, al
    in al, InterruptMask
    or al, al
    jnz BoardError
    mov al, $FF
    out InterruptMask, al
    in al, InterruptMask
    add al, 1
    jnz BoardError
    cld

    ; The hardware's interrupts, 8 to 15.
    mov cx, 8
    mov di, TimerVector
    NextVector:
    mov ax, UnexpectedInterrupt-ROM_BASE
    stosw
    mov ax, BIOS_SEGMENT
    stosw
    add bx, 4                           ; nothing uses it
    loop NextVector
    xor ah, ah                          ; <UnexpectedInterrupt> sets it to 1
    sti

    ; With all of them masked, none may come.
    sub cx, cx
    Wait:
    loop Wait
    WaitMore:
    loop WaitMore
    or ah, ah
    jz TestTimer                        ; no interrupt came

    ; One long beep, and one short.
    BoardError:
    mov dx, $0101
    call ErrorBeeps
    cli
    hlt
.endproc

;; Tests that the timer's counter 0 is neither too slow nor too fast.
;; Also: D7 (PCTR81)
.proc TestTimer
    mov ah, 0
    xor ch, ch

    ; Let the timer through, and have counter 0 count down from 22, once.
    mov al, $FE
    out InterruptMask, al
    mov al, %00010000                   ; counter 0, its low byte alone, once
    out TimerControl, al
    mov cl, $16                         ; as many times round the loop as well
    mov al, cl
    out Timer0, al
    WaitForTick:
    test ah, $FF
    jnz Ticked
    loop WaitForTick
    jmps TestInterrupts::BoardError     ; it took too long

    ; Now it counts down from 255, and may not end within 18 rounds.
    Ticked:
    mov cl, 18
    mov al, $FF
    out Timer0, al
    mov ah, 0
    mov al, $FE
    out InterruptMask, al
    WaitWithoutTick:
    test ah, $FF
    jnz TestInterrupts::BoardError
    loop WaitWithoutTick
    jmp StartTimer
.endproc

;; An interrupt that nothing expects: turns all of the hardware's interrupts off. The startup's tests see by AH that it
;; came.
;; Out: AH = 1
;; Also: D11 (PCTR81)
.proc UnexpectedInterrupt
    mov ah, 1
    push ax
    mov al, $FF
    out InterruptMask, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    pop ax
    iret
.endproc

;; Interrupt 2: shows a memory's parity error, and halts. The memory on the board and the memory on the expansion bus
;; have a message each.
;; Keeps: AX
;; Also: NMI_INT (PCTR81)
.proc NmiInterrupt
    push ax
    in al, BoardStatus
    test al, $40
    jz TryBoard
    mov si, ExpansionParityMessage-ROM_BASE
    mov cx, $000E
    jmps Show
    TryBoard:
    test al, $80
    jz Done                             ; neither, so it is not the memory
    mov si, BoardParityMessage-ROM_BASE
    mov cx, $000E
    Show:
    mov ax, 0                           ; mode 0, which <SetMode> makes 7 for the monochrome adapter
    int $10
    call PrintMessage
    cli
    hlt
    Done:
    pop ax
    iret
.endproc

;; What follows the place and the wrong bits of bad memory.
;; Also: E1 (PCTR81)
MemoryMessage:
    .byte " 201"

;; Sets the vectors of the services up, from interrupt $10 on, starts the time of day, and resets the keyboard.
;; Also: TST8 (PCTR81)
.proc StartTimer
    cld
    mov di, DisplayVector

    ; The table has four bytes for each interrupt.
    push cs
    pop ds
.if VERSION = 2
    mov si, VectorTable-ROM_BASE+32
    mov cx, $0020                       ; in words
.else
    mov si, $FF13
    mov cx, $0020
    rep
    movsw
.endif
    mov al, $FF
    out InterruptMask, al

    ; Counter 0 divides by 65,536, which gives 18.2 interrupts a second.
    mov al, $36
    out TimerControl, al
    mov al, 0
    out Timer0, al
.if VERSION = 2
    rep
    movsw
.endif
    out Timer0, al                      ; the count's high byte
    mov ax, BIOS_DATA
    mov ds, ax

    ; A keyboard answers its reset with $AA.
    call ResetKeyboard
    cmp bl, $AA
    je TestBasicRoms

    ; Without one, see whether the factory's plug pulls the keyboard's data low. Then the tests run for ever.
    mov al, $3C                         ; the keyboard's clock low
    out BoardControl, al
    nop
    nop
    in al, KeyboardData
    and al, $FF                         ; a 1 came in, so there is no such plug
    jnz KeyboardOn
    inc byte [FactoryTest]
    es
    mov word [TimerVector], BlinkInterrupt-ROM_BASE ; a light that blinks
    es
    mov word [TimerVector+2], BIOS_SEGMENT
    mov al, $FE
    out InterruptMask, al
    KeyboardOn:
    mov al, $CC                         ; its clock on, its data cleared
    out BoardControl, al
    ; Falls into <TestBasicRoms>.
.endproc

;; Adds up the bytes of Cassette BASIC's four ROMs, and beeps once long and once short when one is wrong.
;; Also: E3 (PCTR81)
.proc TestBasicRoms
    mov dl, 4
    mov bx, $6000                       ; $F6000; each time BX goes on to the next
    NextRom:
    call ChecksumRom
    jne RomBad
    dec dl
    jnz NextRom
    jmps ReadSwitches
    nop
    RomBad:
    mov dx, $0101
    call ErrorBeeps
    ; Falls into <ReadSwitches>.
.endproc

;; Reads the switches, and takes the display that they tell of.
;; Also: E6 (PCTR81)
.proc ReadSwitches
    in al, KeyboardData
    mov ah, 0
    mov [Equipment], ax
    and al, $30                         ; the display's switches
    jnz TestDisplay
    jmp TestAddedMemory                 ; there is none
.endproc

;; Tests the display adapter: its memory, and that its two status bits come and go.
;; In: AL = the display's switches, bits 4 and 5, AH = 0
;; Also: E7 (PCTR81)
.proc TestDisplay
    xchg ah, al
    cmp ah, $30
    je SetMode                          ; the monochrome adapter
    inc al
    cmp ah, $20
    jne SetMode
    mov al, 3                           ; the color adapter with 80 columns, else 40

    ; AH has the switches from here on, and is on the stack as well.
    SetMode:
    push ax
    sub ah, ah
    int $10
    pop ax
    push ax

    ; The memory's segment and size, and the mode register, of the monochrome adapter, and then the color one.
    mov bx, $B000
    mov dx, MonochromeMode
    mov cx, 4096
    mov al, 1
    cmp ah, $30
    je TestDisplayMemory
    mov bx, $B800
    mov dx, ColorMode
    mov cx, $4000                       ; 16K
    dec al
    TestDisplayMemory:
    out dx, al                          ; the display off for the test
    mov es, bx
    mov ax, BIOS_DATA
    mov ds, ax
    cmp word [RestartFlag], WARM_START
    je ShowBar                          ; a warm start
    mov ds, bx
    call TestMemory
    je ShowBar

    ; One long beep, and two short.
    mov dx, $0102
    call ErrorBeeps

    ; Show 40 blanks in reverse, so that there is something to see.
    ShowBar:
    pop ax
    push ax
    mov ah, 0
    int $10
    mov ax, $7020
    sub di, di
    mov cx, 40
    cld                                 ; <TestMemory> left it down
    rep
    stosw

    ; Bits 3 and 0 of the status port have to change, in that order. On the color adapter they are the vertical retrace
    ; and the display's blanking. On the monochrome adapter they are the dots, which the bar makes, and the horizontal
    ; drive.
    pop ax
    push ax
    cmp ah, $30
    ; MOV leaves the flags as they are.
    mov dx, MonochromeStatus
    je TestStatus
    mov dx, ColorStatus
    TestStatus:
    mov ah, 8

    ; Each has to be 1 and then 0 within 65,536 reads.
    NextBit:
    sub cx, cx
    WaitForOn:
    in al, dx
    and al, ah
    jnz IsOn
    loop WaitForOn
    jmps LineError
    IsOn:
    sub cx, cx
    WaitForOff:
    in al, dx
    and al, ah
    jz IsOff
    loop WaitForOff
    jmps LineError
    IsOff:
    mov cl, 3
    shr ah, cl                          ; bit 0, and then no bit
    jnz NextBit
    jmps ShowCursor
    LineError:
    mov dx, $0102
    call ErrorBeeps

    ; Set the mode again, which clears the screen.
    ShowCursor:
    pop ax
    mov ah, 0
    int $10
    ; Falls into <TestAddedMemory>.
.endproc

;; Works out the memory's size from the switches, and tests what is above the first 16K, unless this is a warm start.
;; Also: E19 (PCTR81)
.proc TestAddedMemory
    mov ax, BIOS_DATA
    mov ds, ax

    ; Bits 2 and 3 have the board's memory, from 16K in steps of 16K.
    mov ah, [Equipment]
    and ah, $0C
    mov al, 4
    mul ah
    add al, 16
    mov dx, ax
    mov bx, ax

    ; The memory on the bus, in blocks of 32K, only counts when the board is full.
    in al, BoardStatus
    and al, $0F
    mov ah, 32
    mul ah
    mov [AddedMemory], ax
    cmp bx, 64                          ; 64K
    je HaveSize
    sub ax, ax
    HaveSize:
    add ax, bx
    mov [MemorySize], ax
    cmp word [RestartFlag], WARM_START
    je Done

    ; The first 16K is tested. BX is the next segment, and CX the kilobytes so far.
    mov bx, $0400
    mov cx, 16
    NextBlock:
    cmp dx, cx
    jbe TestExpansion                   ; the board's memory is done
    mov ds, bx
    mov es, bx
    add cx, 16
    add bx, $0400
    push cx
    push bx
    push dx
    call TestMemory16K
    pop dx
    pop bx
    pop cx
    je NextBlock

    ; Show where the memory failed: the segment's high byte, the wrong bits, and the message.
    mov dx, ds
    mov ch, al
    mov al, dh
    mov cl, 4
    shr al, cl
    call PrintDigit
    mov al, dh
    and al, $0F
    call PrintDigit
    mov al, ch
    mov cl, 4
    shr al, cl
    call PrintDigit
    mov al, ch
    and al, $0F
    call PrintDigit
    mov si, MemoryMessage-ROM_BASE
    mov cx, 4
    call PrintMessage
    Done:
    jmp TestKeyboard

    ; The board's memory is done. The bus's starts at 64K, and goes by DX and CX from 0 again.
    TestExpansion:
    mov ax, BIOS_DATA
    mov ds, ax
    mov dx, [AddedMemory]
    or dx, dx
    jz Done
    mov cx, 0
    cmp bx, $1000
    ja Done                             ; it is done as well
    mov bx, $1000
    jmps NextBlock
.endproc

;; Shows a hexadecimal digit.
;; In: AL = the digit, 0 to 15
;; Out: AH = <DisplayMode>, BH = 0
;; Also: XLAT_PRINT_CODE (PCTR81)
.proc PrintDigit
    push ds
    push cs
    pop ds
.if VERSION = 2
    mov bx, HexDigits-ROM_BASE
.else
    mov bx, $E4B7
.endif
    xlat
    mov ah, 14
    mov bh, 0
    int $10
    pop ds
    ret
.endproc

;; The keyboard is bad.
;; Also: F1 (PCTR81)
KeyboardMessage:
    .byte " 301"

;; The cassette's circuits are bad.
;; Also: F2 (PCTR81)
CassetteMessage:
    .byte "131"

;; The diskette controller or drive 0 is bad.
;; Also: F3 (PCTR81)
DisketteMessage:
    .byte "601"

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (PCTR81)
PossiblePrinters:
    .word $03BC
    .word $0378
    .word $0278
PossiblePrintersEnd:

;; The digits of <PrintDigit>.
;; Also: ASCII_TBL (PCTR81)
HexDigits:
    .byte "0123456789ABCDEF"

;; Tests the keyboard, and sets all of the vectors up.
;; Also: TST12 (PCTR81)
.proc TestKeyboard
    mov ax, BIOS_DATA
    mov ds, ax
    cmp byte [FactoryTest], 1
    je SetVectors                       ; the factory's tests have no keyboard
    call ResetKeyboard
    jcxz KeyboardError                  ; nothing came
    mov al, $4D                         ; the keyboard on
    out BoardControl, al
    cmp bl, $AA
    jne KeyboardError

    ; A key that is stuck sends its scan code again.
    mov al, $CC
    out BoardControl, al
    mov al, $4C
    out BoardControl, al
    sub cx, cx
    Wait:
    loop Wait
    in al, KeyboardData
    cmp al, 0                           ; none is
    je SetVectors

    ; Which key.
    mov ch, al
    mov cl, 4
    shr al, cl
    call PrintDigit
    mov al, ch
    and al, $0F
    call PrintDigit
    KeyboardError:
    mov si, KeyboardMessage-ROM_BASE
    mov cx, 4
    call PrintMessage

    ; Interrupts 8 to $1F.
    SetVectors:
    sub ax, ax
    mov es, ax
    mov cx, 24*2                        ; in words
    push cs
    pop ds
.if VERSION = 2
    mov si, VectorTable-ROM_BASE
.else
    mov si, $FEF3
.endif
    mov di, TimerVector
    cld
    rep
    movsw
    ; Falls into <TestCassette>.
.endproc

;; Tests the cassette's circuits: with the motor off, its output comes back to its input, where the length of a pulse is
;; measured.
.proc TestCassette
    mov ax, BIOS_DATA
    mov ds, ax

    ; Counter 2 goes to the cassette, without the speaker, and the motor is off.
    mov al, $4D
    out BoardControl, al
    mov al, $FF                         ; the hardware's interrupts off
    out InterruptMask, al

    ; The output changes every 517 microseconds.
    mov al, $B6
    out TimerControl, al
    mov ax, 1235                        ; 1,193,182/1,235 periods a second
    out Timer2, al
    mov al, ah
    out Timer2, al

    ; Measure the time between two edges. CX is 0 if there was none.
    in al, BoardStatus
    and al, $10
    mov [TapeLevel], al
    call ReadHalfPeriod
    call ReadHalfPeriod
    jcxz CassetteError
    cmp bx, $0540                       ; <TestCassette> allows 1,040 to 1,343 of the timer's counts
    jnc CassetteError
    cmp bx, $0410
    jnc TestDiskette
    CassetteError:
    mov si, CassetteMessage-ROM_BASE
    mov cx, 3
    call PrintMessage
    ; Falls into <TestDiskette>.
.endproc

;; Tests the diskette controller and drive 0, if the switches say that there are drives.
;; Also: F9 (PCTR81)
.proc TestDiskette
    mov al, $FC                         ; the timer and the keyboard may interrupt
    out InterruptMask, al
    mov al, [Equipment]
    test al, 1
    jnz HasDrives                       ; are there drives?
    jmp WithoutDrives

    ; Let the controller interrupt as well, and reset it.
    HasDrives:
    mov al, $BC
    out InterruptMask, al
    mov ah, 0
    int $13
    test ah, $FF
    jnz DisketteError

    ; Start drive 0's motor, and give it time.
    mov dx, DisketteControl
    mov al, $1C                         ; drive 0's motor, interrupts and DMA on, and no reset
    out dx, al
    sub cx, cx
    Wait:
    loop Wait
    WaitMore:
    loop WaitMore

    ; Seek track 1, which goes to track 0 first, and then track 34.
    xor dx, dx
    mov ch, 1
    mov [DrivesAtHome], dl
    call MoveToTrack
    jc DisketteError
    mov ch, 34
    call MoveToTrack
    jnc MotorOff
    DisketteError:
    mov si, DisketteMessage-ROM_BASE
    mov cx, 3
    call PrintMessage
    MotorOff:
    mov al, $0C                         ; motors off
    mov dx, DisketteControl
    out dx, al
    ; Falls into <FindPorts>.
.endproc

;; Sets the keyboard's buffer up, looks for printers, serial adapters and the game adapter, and starts the system.
;; Also: F15 (PCTR81)
.proc FindPorts
    ; An empty buffer.
    mov word [KeyBufferHead], KeyBuffer
    mov word [KeyBufferTail], KeyBuffer

    ; A printer's port gives back what was written to it.
    mov bp, PossiblePrinters-ROM_BASE
    mov si, 0
    NextPrinter:
    cs
    mov dx, [bp+0]
    mov al, $AA
    out dx, al
    sub al, al
    in al, dx
    cmp al, $AA
    jne NoPrinter
    mov [si+PrinterPorts], dx           ; the ports that are there, first ones first
    inc si
    inc si
    NoPrinter:
    inc bp
    inc bp
    cmp bp, PossiblePrintersEnd-ROM_BASE
    jne NextPrinter

    ; A serial adapter has zeros in the high bits of its register of interrupts.
    mov bx, 0
    mov dx, $03FA
    in al, dx
    test al, $F8
    jnz SecondSerial
    mov word [bx+SerialPorts], $03F8    ; <SerialPorts>
    inc bx
    inc bx
    SecondSerial:
    mov dx, $02FA
    in al, dx
    test al, $F8
    jnz SetEquipment
    mov word [bx+SerialPorts], $02F8
    inc bx
    inc bx

    ; SI is twice the number of printers, and BX twice the number of serial adapters.
    SetEquipment:
    mov ax, si
    mov cl, 3                           ; to bits 14 and 15
    ror al, cl
    or al, bl
    mov [Equipment+1], al
    mov dx, GamePort
    in al, dx
    test al, $0F                        ; its sticks' bits are 0 until they are asked for
    jnz NoGame
    or byte [Equipment+1], 16
    NoGame:
    mov al, $80                         ; memory errors interrupt from now on
    out NmiMask, al
    cmp byte [FactoryTest], 1
    je StartSystem
    mov dx, 1                           ; one short beep: the tests are over
    call ErrorBeeps
    StartSystem:
    jmp BootServices
.endproc

;; Goes on without a test of the drives. The factory's tests start over.
;; Also: F22 (PCTR81)
.proc WithoutDrives
    cmp byte [FactoryTest], 1
    jne GoOn
    jmp TestProcessor
    GoOn:
    jmp FindPorts
.endproc
