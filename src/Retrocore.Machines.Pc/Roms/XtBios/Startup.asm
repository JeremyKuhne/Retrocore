; retrocore: style=strict

;; The startup: its tests in the order they run.

;; The 8K part's number and the copyright.
Copyright:
.if VERSION >= 2
    .byte "62X0890 COPR. IBM 1986"
.else
    .byte "62X0851 COPR. IBM 1986"
.endif

;; Where <ChecksumRom> returns to when <TestRom> has gone to it, before there is memory for a stack.
;; Also: C1 (XTTR83)
ChecksumReturn:
    .word TestDma-ROM_BASE

;; Where <TestMemory> returns to when <TestLowMemory> has gone to it, before there is memory for a stack.
;; Also: C2 (XTTR83)
MemoryReturn:
    .word FindMemory-ROM_BASE

;; What follows the kilobytes that have been tested so far. It goes back to the line's start, for the next number.
;; Also: F3B (XTTR83)
MemoryGoodMessage:
    .byte " KB OK", CARRIAGE_RETURN

;; The length of <MemoryGoodMessage>.
MEMORY_GOOD_LENGTH = *-MemoryGoodMessage

;; Loads a program from the factory's test device on the keyboard's plug, and runs it. First comes its length, the low
;; byte before the high one.
;; Also: MFG_BOOT (XTTR83)
.proc LoadFactoryTest
    call ReadScanCode
    mov bh, bl
    call ReadScanCode
    mov ch, bl
    mov cl, bh

    ; The bytes are read without the keyboard's interrupt: the controller says when one has come.
.if VERSION >= 2
    cli
    cld
    mov al, $FD
    out InterruptMask, al
    mov di, FactoryProgram
.else
    cld
    cli
    mov di, FactoryProgram
    mov al, $FD
    out InterruptMask, al
.endif
    mov al, $0A                         ; <InterruptControl> gives what asks to interrupt
    out InterruptControl, al
    mov dx, BoardControl
.if VERSION = 1
    mov bx, $4CCC                       ; BL clears a scan code, and BH lets the next one come
    mov ah, %00000010                   ; the keyboard's interrupt
.endif
    ;; Also: TST (XTTR83)
    NextByte:
.if VERSION >= 2
    mov al, $CC                         ; clears a scan code
    out dx, al
    mov al, $4C                         ; lets the next one come
.else
    mov al, bl
    out dx, al
    mov al, bh
.endif
    out dx, al
    dec dx                              ; <KeyboardData>
    ;; Also: TST1 (XTTR83)
    WaitForByte:
    in al, InterruptControl
.if VERSION >= 2
    and al, %00000010                   ; the keyboard's interrupt
.else
    and al, ah
.endif
    jz WaitForByte
    in al, dx
    stosb
    inc dx
    loop NextByte
    jmpf 0:FactoryProgram
.endproc

    .res $FE05B-*, $CC

;; Starts the machine: the 8088 comes here from <PowerOn>, and Ctrl, Alt and Del from <KeyboardInterrupt>. There is no
;; stack yet. A fault that a test finds before the display and the speaker work halts the machine, and one in the first
;; 64K of memory shows at <StartupCode> for ever.
;;
;; This part tests the flags and the registers.
;; Also: START (XTTR83), RESET (XTTR83)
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
    jbe Halt
    js Halt
    jp Halt
    lahf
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
    jmps WriteRegisters
    CheckZeros:
    or ax, di                           ; AX and DI are both 0
    jz TestRom
    ;; Also: ERR01 (XTTR83)
    Halt:
    hlt
.endproc

;; Turns off what might disturb the tests, and adds up this ROM's bytes.
;; Also: C10 (XTTR83)
.proc TestRom
    ; The parity checks' interrupt, and the display adapters. AL = 0.
    out NmiMask, al
    out DmaPage1, al
    mov dx, ColorMode
    out dx, al
    inc al                              ; the monochrome adapter's high resolution bit stays on
    mov dl, $B8
    out dx, al
    mov al, $89                         ; A and B out, for <StartupCode>, and C in
    out BoardModes, al
    mov al, %10100101
    out BoardControl, al
    mov al, 1
    out StartupCode, al

    ; The checksum's return address is in this ROM, as there is no memory for a stack yet.
    mov ax, cs
    mov ss, ax
    mov ds, ax
    cld
    mov bx, 0
    mov sp, ChecksumReturn-ROM_BASE
    jmp ChecksumRom
.endproc

;; Tests the timer's counter 1 and the DMA controller, and starts the refresh of the memory, which takes both.
;; Also: C11 (XTTR83)
.proc TestDma
    jne TestProcessor::Halt
    mov al, 2
    out StartupCode, al
    mov al, 4                           ; the DMA controller off
    out DmaCommand, al

    ; Counter 1 counts down from 256: each of its bits has to be 1 at some time. BL and CX are 0 from the checksum.
    mov al, TIMER1_REFRESH
    out TimerControl, al
    mov al, cl
    out Timer1, al
    ;; Also: C12 (XTTR83)
    WaitForOnes:
    mov al, TIMER1_LATCH
    out TimerControl, al
    cmp bl, $FF                         ; every bit has been
    je AllOnes
    in al, Timer1
    or bl, al
    loop WaitForOnes
    hlt

    ; And then each has to be 0.
    ;; Also: C13 (XTTR83)
    AllOnes:
    mov al, bl
    sub cx, cx
    out Timer1, al
    ;; Also: C14 (XTTR83)
    WaitForZeros:
    mov al, TIMER1_LATCH
    out TimerControl, al
    nop
    nop
    in al, Timer1
    and bl, al
    jz TestRegisters
    loop WaitForZeros
    hlt

    ; Write to the addresses and counts of all four channels, and read them back: all ones, then zeros.
    ;; Also: C15 (XTTR83)
    TestRegisters:
    mov al, 3
    out StartupCode, al
    out DmaReset, al
    mov al, $FF
    ;; Also: C16 (XTTR83)
    NextPattern:
    mov bl, al
    mov bh, al
    mov cx, 8
    mov dx, DmaAddress0
    ;; Also: C17 (XTTR83)
    NextRegister:
    out dx, al                          ; the low byte
    push ax                             ; only to let time go by
    out dx, al                          ; the high byte
    mov al, 1
    in al, dx
    mov ah, al
    in al, dx
    cmp bx, ax
    je RegisterGood
    Stop:
    hlt
    ;; Also: C18 (XTTR83)
    RegisterGood:
    inc dx
    stc
    loop NextRegister
    jnc Stop
    inc al
    jz NextPattern

    ; Channel 0 reads 64K without end, one byte for each of the timer's requests. That refreshes the memory.
    mov ds, bx                          ; BX = 0
    mov es, bx
    mov al, $FF
    out DmaCount0, al
    push ax
    out DmaCount0, al
    mov al, $58                         ; channel 0, one read at a time, starting over at its end
    out DmaMode, al
    mov al, 0                           ; the controller on
    mov ch, al
    out DmaCommand, al
    push ax
    out DmaMask, al                     ; channel 0 on

    ; Ask for a refresh every 15 microseconds.
    mov al, 18                          ; 18/1,193,182 of a second
    out Timer1, al

    ; The other channels move one byte at a time too. Channel 0 may not ask once the timer has just begun.
    mov al, $41                         ; a verify, on channel 1
    out DmaMode, al
    push ax
    in al, DmaCommand
    and al, %00010000                   ; channel 0's request
    jz SetOthers
    hlt
    ;; Also: C18C (XTTR83)
    SetOthers:
    mov al, $42
    out DmaMode, al
    mov al, $43
    out DmaMode, al
    ; Falls into <TestLowMemory>.
.endproc

;; Tests the first 64K of memory, or only clears them after a warm start.
.proc TestLowMemory
    lodsw                               ; gets the memory going
    lodsw
    lodsw
    lodsw

    ; DS, ES and DI are 0. BX keeps <RestartFlag>, and BP whether the keyboard had 101 keys, as the clearing overwrites
    ; them.
    mov bx, [BIOS_DATA*16+RestartFlag]
    mov bp, [BIOS_DATA*16+KeyboardType]
.if VERSION >= 2
    cmp bp, 16                          ; <ENHANCED_KEYBOARD>
    je ClearLow
    sub bp, bp
    ClearLow:
.endif
    mov cx, $8000                       ; words
.if VERSION >= 2
    sub ax, ax
    rep
    stosw
.endif
    cmp bx, WARM_START
.if VERSION >= 2
    je FindSize
.else
    je ClearLowMemory
.endif
    mov sp, MemoryReturn-ROM_BASE       ; <TestMemory> returns to <FindMemory>
.if VERSION >= 2
    mov cx, $8000
.endif
    jmp TestMemory
.endproc

;; Comes from the test of the first 64K of memory. When they are bad, shows the wrong bits and 4 at
;; <StartupCode> by turns, for ever.
;; In: zero = set when they are good, AL = the bits that were wrong
;; Also: C24 (XTTR83)
.proc FindMemory
    jz FindSize
.if VERSION >= 2
    mov bl, 4
.else
    mov bl, al
    mov al, 4
.endif
    ;; Also: C24A (XTTR83)
    ShowFault:
    out StartupCode, al
    sub cx, cx
    ;; Also: C24B (XTTR83)
    Wait:
    loop Wait
.if VERSION >= 2
    xchg ax, bx
.else
    xchg bl, al
.endif
    jmps ShowFault
.endproc

.if VERSION = 1

;; Clears the first 64K of memory, after a warm start.
;; Also: CLR_STG (XTTR83)
.proc ClearLowMemory
    sub ax, ax
    rep
    stosw
    ; Falls into <FindSize>.
.endproc
.endif

;; Finds how much memory there is, by writing to each 16K of it, and clears it, as its parity bits are random until
;; then.
;; In: BX = what <RestartFlag> was after a warm start, or else what <TestMemory> left, which isn't <WARM_START>
;; Also: HOW_BIG (XTTR83)
.proc FindSize
    mov [BIOS_DATA*16+RestartFlag], bx
.if VERSION = 1
    cmp bp, 16                          ; <ENHANCED_KEYBOARD>
    je KeepKeyboard
    sub bp, bp
    KeepKeyboard:
.endif
    mov [BIOS_DATA*16+KeyboardType], bp
    sub bp, bp                          ; no fault so far

    ; DX is the next segment, and BX the kilobytes so far.
.if VERSION >= 2
    mov dx, $1000
    mov bx, 64
.else
    mov dx, $0400
    mov bx, 16
.endif
    ;; Also: FILL_LOOP (XTTR83)
    NextBlock:
    mov es, dx
    sub di, di
    mov ax, $AA55
.if VERSION = 1
    mov cx, ax
.endif
    es
    mov [di], ax
.if VERSION >= 2
    cld                                 ; lets time go by
    es
    xor ax, [di]
    cld
.else
    mov al, $0F                         ; something else on the bus meanwhile
    es
    mov ax, [di]
    xor ax, cx
.endif
    jnz SetSize                         ; no memory here
    mov cx, $2000
    rep
    stosw                               ; zeros, as AX is 0
    add dx, $0400
    add bx, 16
    cmp dh, $A0                         ; the display adapters' memory comes next
    jne NextBlock
    ;; Also: HOW_BIG_END (XTTR83)
    SetSize:
    mov [BIOS_DATA*16+MemorySize], bx
    mov ax, STARTUP_STACK
    mov ss, ax
    mov sp, STARTUP_STACK_TOP
    ; Falls into <StartInterrupts>.
.endproc

;; Sets up the interrupt controller, the vectors and the switches' settings. If the keyboard's plug has the factory's
;; test device, runs the program that it sends.
;; Also: C25 (XTTR83)
.proc StartInterrupts
    ; One controller, whose interrupts are edges, and are 8 to 15 for the 8088.
    mov al, $13
    out InterruptControl, al
    mov al, 8
    out InterruptMask, al
    mov al, 9
    out InterruptMask, al
    mov al, $FF
    out InterruptMask, al

    ; Point the first 32 interrupts at <UnexpectedInterrupt>.
    push ds
    mov cx, 32
    sub di, di
    mov es, di
    ;; Also: D3 (XTTR83)
    NextVector:
    mov ax, UnexpectedInterrupt-ROM_BASE
    stosw
    mov ax, cs
    stosw
    loop NextVector

    ; The vectors of the services, from interrupt $10 on. Their segment is the BIOS's already.
    mov di, DisplayVector
    push cs
    pop ds
    ; The table has two bytes for each interrupt.
    mov si, VectorTable-ROM_BASE+16
    mov cx, 16
    ;; Also: D3A (XTTR83)
    NextService:
    movsw
    inc di
    inc di
    loop NextService

    ; Read the switches, first 1 to 4 and then 5 to 8.
    pop ds
    push ds
.if VERSION >= 2
    mov word [FontVector+2], 0          ; no shapes of characters from 128
.endif
    in al, BoardStatus
    and al, $0F
    mov ah, al
    mov al, %10101101
    out BoardControl, al
    nop
    in al, BoardStatus
    mov cl, 4
    rol al, cl
    and al, $F0
    or al, ah
    sub ah, ah
    mov [BIOS_DATA*16+Equipment], ax
    mov al, $99                         ; A in again, for the keyboard
    out BoardModes, al

    ; A keyboard answers its reset with $AA, and the factory's test device with $65. $EA is taken for a 101-key
    ; keyboard, whose own manual says $AA: then its first <MARK_E0> or <MARK_E1> tells.
    call ResetKeyboard
    cmp bl, $EA
    jne NotEnhanced
    mov byte [BIOS_DATA*16+KeyboardType], ENHANCED_KEYBOARD
    jmps TestDisplay
.if VERSION = 1
    nop
.endif
    NotEnhanced:
    cmp bl, $AA
    je TestDisplay
    cmp bl, $65
    jne TryFactoryPlug
    jmp LoadFactoryTest

    ; Without either, see whether the factory's plug pulls the keyboard's data low. Then <FactoryTest> is set.
    ;; Also: D3B (XTTR83)
    TryFactoryPlug:
    or bl, bl
    jnz TestDisplay
    mov al, $38                         ; the keyboard's clock low
    out BoardControl, al
    nop
    nop
    in al, KeyboardData
    and al, $FF                         ; a 1 came in, so there is no such plug
    jnz TestDisplay
    inc byte [BIOS_DATA*16+FactoryTest]
    ; Falls into <TestDisplay>.
.endproc

;; Sets both display adapters up, whichever are there, and tests the one that the switches tell of: its memory, and that
;; its two status bits come and go.
;; Also: E6 (XTTR83)
.proc TestDisplay
    mov ax, [BIOS_DATA*16+Equipment]
    push ax
    mov al, $30                         ; as if the switches told of the monochrome adapter
    mov [BIOS_DATA*16+Equipment], ax
    sub ah, ah
    int $10
    mov al, $20                         ; and of the color adapter
    mov [BIOS_DATA*16+Equipment], ax
    sub ah, ah
    int $10
    pop ax
    mov [BIOS_DATA*16+Equipment], ax
    and al, $30                         ; the display's switches
    jnz HasDisplay
    mov di, DisplayVector
    mov word [di], UnexpectedInterrupt::Return-ROM_BASE ; there is none, so its services do nothing
    jmp StartDisplayRoms
    ;; Also: E7 (XTTR83)
    HasDisplay:
    cmp al, $30
    je SetMode                          ; the monochrome adapter
.if VERSION >= 2
    mov ah, 1
.else
    inc ah
.endif
    cmp al, $20
    jne SetMode
    mov ah, 3                           ; the color adapter with 80 columns, else 40
    ;; Also: E8 (XTTR83)
    SetMode:
    xchg ah, al
    push ax

    ; AH has the switches from here on, and is on the stack as well.
    sub ah, ah
    int $10
    pop ax
    push ax

    ; The memory's segment and size in words, and the mode register, of the monochrome adapter, and then the color one.
    mov bx, MONOCHROME_MEMORY
    jmps TestDisplayRest
.endproc

    .res $FE2C3-*, $CC

;; Where the PC's BIOS has <NmiInterrupt>, for programs that go there.
.proc OldNmi
    jmp NmiInterrupt
.endproc

;; The rest of <TestDisplay>.
;; In: BX = the monochrome adapter's memory, AH = the display's switches
.proc TestDisplayRest
    mov dx, MonochromeMode
    mov cx, 2048
    mov al, 1
    cmp ah, $30
    je TestDisplayMemory
    mov bh, $B8                         ; $B800
    mov dx, ColorMode
    mov ch, $20                         ; 8,192
    dec al
    ;; Also: E9 (XTTR83)
    TestDisplayMemory:
    out dx, al                          ; the display off for the test
    cmp word [BIOS_DATA*16+RestartFlag], WARM_START
    mov es, bx
    je ShowBar
    mov ds, bx
    call TestMemory
    jne DisplayError

    ; Show 40 blanks in reverse, so that there is something to see.
    ;; Also: E10 (XTTR83)
    ShowBar:
    pop ax
    push ax
    mov ah, 0
    int $10
    mov ax, $7020
    ;; Also: E10A (XTTR83)
    WriteBar:
    sub di, di
    mov cx, 40
    rep
    stosw

    ; Bits 3 and 0 of the status port have to change, in that order. On the color adapter they are the vertical retrace
    ; and the display's blanking. On the monochrome adapter they are the dots, which the bar makes, and the horizontal
    ; drive.
    pop ax
    push ax
    cmp ah, $30
    mov dx, MonochromeStatus
    je TestStatus
    mov dx, ColorStatus
    ;; Also: E11 (XTTR83)
    TestStatus:
    mov ah, 8

    ; Each has to be 1 and then 0 within 65,536 reads.
    ;; Also: E12 (XTTR83)
    NextBit:
    sub cx, cx
    ;; Also: E13 (XTTR83)
    WaitForOn:
    in al, dx
    and al, ah
    jnz IsOn
    loop WaitForOn
    jmps DisplayError
    ;; Also: E14 (XTTR83)
    IsOn:
    sub cx, cx
    ;; Also: E15 (XTTR83)
    WaitForOff:
    in al, dx
    and al, ah
    jz IsOff
    loop WaitForOff

.if VERSION >= 2
    ; One long beep, and two short.
.else
    ; One long beep, and two short. The fault's number is meant for <FactoryError>, but DS is what was pushed last, AX,
    ; and not <BIOS_DATA>.
.endif
    ;; Also: E17 (XTTR83)
    DisplayError:
.if VERSION >= 2
    xor dx, dx
    mov ds, dx
    mov byte [BIOS_DATA*16+FactoryError], 6
.else
    pop ds
    push ds
    mov byte [FactoryError], 6
.endif
    mov dx, $0102
    call ErrorBeeps
    jmps ShowCursor
    ;; Also: E16 (XTTR83)
    IsOff:
    mov cl, 3
    shr ah, cl                          ; bit 0, and then no bit
    jnz NextBit

    ; Set the mode again, which clears the screen.
    ;; Also: E18 (XTTR83)
    ShowCursor:
    pop ax
    mov ah, 0
    int $10
    ; Falls into <StartDisplayRoms>.
.endproc

;; Looks for ROMs on display adapters, from $C0000 to $C7FFF, and lets each set itself up.
;; Also: E18_1 (XTTR83)
.proc StartDisplayRoms
    mov dx, $C000
    ;; Also: E18A (XTTR83)
    NextRom:
    mov ds, dx
    sub bx, bx
    mov ax, [bx]
.if VERSION >= 2
    cld                                 ; lets the bus settle
    cld
.else
    push bx                             ; lets the bus settle
    pop bx
.endif
    cmp ax, $AA55                       ; how each such ROM starts
    jnz Skip
    call StartRom
    jmps IsLast
    ;; Also: E18B (XTTR83)
    Skip:
    add dx, $0080                       ; 2K on
    ;; Also: E18C (XTTR83)
    IsLast:
    cmp dx, $C800
    jl NextRom
    ; Falls into <TestInterrupts>.
.endproc

;; Tests the interrupt controller.
;; Also: C21 (XTTR83)
.proc TestInterrupts
    pop ds
    mov byte [BIOS_DATA*16+FactoryError], 5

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

    ; With all of them masked, none may come. AL = 0.
    mov [BIOS_DATA*16+InterruptSeen], al
    sti
    sub cx, cx
    ;; Also: D4 (XTTR83)
    Wait:
    loop Wait
    ;; Also: D5 (XTTR83)
    WaitMore:
    loop WaitMore
    cmp byte [BIOS_DATA*16+InterruptSeen], 0
    jz TestTimer
    ;; Also: D6 (XTTR83)
    BoardError:
    mov si, BoardMessage-ROM_BASE
    call PrintMessage
    cli
    hlt
.endproc

;; Tests that the timer's counter 0 is neither too slow nor too fast, and starts the time of day.
;; Also: D7 (XTTR83)
.proc TestTimer
    mov byte [BIOS_DATA*16+FactoryError], 2

    ; Let the timer through, and have counter 0 count down from 22, once.
    mov al, $FE
    out InterruptMask, al
    mov al, %00010000                   ; counter 0, its low byte alone, once
    out TimerControl, al
    mov cx, $0016                       ; as many times round the loop as well
    mov al, cl
    out Timer0, al
    ;; Also: D8 (XTTR83)
    WaitForTick:
    test byte [BIOS_DATA*16+InterruptSeen], 1
    jnz Ticked
    loop WaitForTick
    jmps TestInterrupts::BoardError     ; it took too long

    ; Now it counts down from 255, and may not end within 12 rounds.
    ;; Also: D9 (XTTR83)
    Ticked:
    mov cl, 12
    mov al, $FF
    out Timer0, al
    mov byte [BIOS_DATA*16+InterruptSeen], 0
    mov al, $FE
    out InterruptMask, al
    ;; Also: D10 (XTTR83)
    WaitWithoutTick:
    test byte [BIOS_DATA*16+InterruptSeen], 1
    jnz TestInterrupts::BoardError
    loop WaitWithoutTick

    ; Counter 0 divides by 65,536, which gives 18.2 interrupts a second.
    mov al, $FF
    out InterruptMask, al
    mov al, TIMER0_SQUARE
    out TimerControl, al
    mov al, 0
    out Timer0, al
    out Timer0, al
    ; Falls into <TestKeyboard>.
.endproc

;; Tests the keyboard, and sets the hardware's interrupts up.
;; Also: TST12 (XTTR83)
.proc TestKeyboard
    mov al, $99                         ; A and C in, and B out
    out BoardModes, al
    mov al, [BIOS_DATA*16+Equipment]
    and al, 1
    jz SetVectors                       ; switch 1 on: the tests run for ever, without a keyboard
    cmp byte [BIOS_DATA*16+FactoryTest], 1 ; the factory's tests have none either
    je SetVectors
    call ResetKeyboard
    jcxz KeyboardError                  ; nothing came
    mov al, $49                         ; the keyboard on
    out BoardControl, al
    cmp bl, $AA
    jne KeyboardError

    ; A key that is stuck sends its scan code again.
    mov al, $C8
    out BoardControl, al
    mov al, $48
    out BoardControl, al
    sub cx, cx
    ;; Also: F5 (XTTR83)
    Wait:
    loop Wait
    in al, KeyboardData
    cmp al, 0                           ; none is
    je SetVectors
    call PrintByte                      ; which key
    ;; Also: F6 (XTTR83)
    KeyboardError:
    mov si, KeyboardMessage-ROM_BASE
    call PrintMessage

    ; The hardware's interrupts, 8 to 15.
    ;; Also: F7 (XTTR83)
    SetVectors:
    push ds
    sub ax, ax
    mov es, ax
    mov cx, 8
    push cs
    pop ds
    mov si, VectorTable-ROM_BASE
    mov di, TimerVector
    ;; Also: F7A (XTTR83)
    NextVector:
    movsw
    inc di
    inc di
    loop NextVector
    pop ds

    ; Two that the table doesn't have, and the segment of Cassette BASIC.
    mov word [NmiVector], OldNmi-ROM_BASE
    mov word [PrintScreenVector], PrintScreen-ROM_BASE
    mov word [BasicVector+2], $F600
.if VERSION = 1
    mov word [FontVector+2], 0          ; no shapes of characters from 128
.endif
    cmp byte [BIOS_DATA*16+FactoryTest], 1
    jne TestExpansionUnit
    mov word [TickVector], BlinkInterrupt-ROM_BASE ; a light that blinks
    mov al, $FE
    out InterruptMask, al
    ; Falls into <TestExpansionUnit>.
.endproc

;; Tests the bus to an expansion unit, if there is one.
;; Also: EXP_IO (XTTR83)
.proc TestExpansionUnit
    ; The latch has to give back $55, and then $AA.
    mov dx, ExpansionData
    mov ax, $5555
    out dx, al
.if VERSION >= 2
    mov al, $0F                         ; something else on the bus meanwhile
.else
    mov al, 1                           ; something else on the bus meanwhile
.endif
    in al, dx
    cmp al, ah
    jne TestAddedMemory
    not ax
    out dx, al
.if VERSION >= 2
    mov al, $0F
.else
    mov al, 1
.endif
    in al, dx
    cmp al, ah
    jne TestAddedMemory

    ; Write to this ROM's segment, which only puts an address on the bus, and see what the unit saw: each of the
    ; address's 16 low bits alone.
    ;; Also: EXP2 (XTTR83)
    TestAddress:
    mov bx, 1
    mov dx, ExpansionBus+1
    mov cx, 16
    ;; Also: EXP3 (XTTR83)
    NextAddress:
    cs
    mov [bx], al
    nop
    in al, dx
    cmp al, bh                          ; the address's high byte
    jne ExpansionError
    inc dx
    in al, dx
    cmp al, bl                          ; its low byte
    jne ExpansionError
    dec dx
    shl bx, 1
    loop NextAddress

    ; And each of the data's eight bits alone.
    mov cx, 8
    mov al, 1
    dec dx
    ;; Also: EXP4 (XTTR83)
    NextData:
    mov ah, al
    out dx, al
    mov al, 1
    in al, dx
    cmp al, ah
    jne ExpansionError
    shl al, 1
    loop NextData
    jmps TestAddedMemory
    ;; Also: EXP_ERR (XTTR83)
    ExpansionError:
    mov si, ExpansionMessage-ROM_BASE
    call PrintMessage
    ; Falls into <TestAddedMemory>.
.endproc

;; Tests the memory above the first 64K, and in version 2 the last 16K of those again, unless this is a warm start, and
;; shows how far it is.
;; Also: E19 (XTTR83)
.proc TestAddedMemory
    call SetDataSegment
    push ds                             ; for <TestDiskette>
    ;; Also: E20 (XTTR83)
    CheckRestart:
    cmp word [RestartFlag], WARM_START
    jne ShowFirst
    jmp StartOptionRoms
.if VERSION >= 2
    ;; Also: E20A (XTTR83)
    ShowFirst:
    mov ax, 64                          ; kilobytes that are good
    call ShowMemorySize
    mov si, [MemorySize]
    mov cl, 6
    shl si, cl                          ; the segment after the memory

    ; Mark each 16K with its segment, so that a block that answers at two addresses shows.
    xor di, di
    mov ax, $0C00
    MarkNext:
    mov ds, ax
    mov word [di], $55AA
    mov [di+2], ax
    add ax, $0400
    cmp ax, si
    jb MarkNext

    ; BX is the block's segment, and AX the kilobytes before it.
    mov bx, $0C00
    mov ax, 48
    ;; Also: E21 (XTTR83)
    NextBlock:
    mov ds, bx
    mov es, bx
    push si
    push bx
    push ax
    xor di, di
    xor al, al                          ; no wrong bits to show
    cmp word [di], $55AA
    jne MemoryError
    cmp [di+2], bx
    jne MemoryError
    mov cx, $2000                       ; words
    call TestMemory
    jnz MemoryError
    pop ax
    add ax, 16
    call ShowMemorySize
    pop bx
    pop si
    add bx, $0400
    cmp bx, si
    jb NextBlock
.else
    ;; Also: E20A (XTTR83)
    ShowFirst:
    mov ax, 64                          ; kilobytes that are good
    jmps ShowSize

    ; CX is the blocks of 16K that are left, and BX the next one's segment.
    ;; Also: E20B (XTTR83)
    FirstShown:
    mov bx, [MemorySize]
    sub bx, 64
    mov cl, 4
    shr bx, cl
    mov cx, bx
    mov bx, $1000
    ;; Also: E21 (XTTR83)
    NextBlock:
    mov ds, bx
    mov es, bx
    add bx, $0400
    push dx
    push cx
    push bx
    push ax
    mov cx, $2000                       ; words
    call TestMemory
    jnz MemoryError
    pop ax
    add ax, 16

    ; Show the size as three digits, and the message.
    ;; Also: PRT_SIZ (XTTR83)
    ShowSize:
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
    cmp ax, 64
    je FirstShown                       ; nothing is on the stack for the first 64K
    pop bx
    pop cx
    pop dx
    loop NextBlock
.endif
    mov al, LINE_FEED
    call PrintCharacter

    ; By now the refresh has gone round its 64K.
    in al, DmaCommand
    and al, 1                           ; channel 0 reached its end
    jnz StartOptionRoms
    pop ds
    mov byte [FactoryError], 3
    jmp TestInterrupts::BoardError

    ; Show where the memory failed: the segment, the wrong bits, and the message. What was good is the memory's size.
    ;; Also: E21A (XTTR83)
    MemoryError:
    mov ch, al
    mov al, CARRIAGE_RETURN
    call PrintCharacter
    mov al, LINE_FEED
    call PrintCharacter
    pop ax
.if VERSION >= 2
    pop bx
    pop si
.else
    add sp, 6
.endif
    mov dx, ds
    pop ds
    push ds
    mov [MemorySize], ax
    mov [FactoryError], dh
    call PrintSegment
    mov al, ch
    call PrintByte
    mov si, MemoryMessage-ROM_BASE
    call PrintMessage
    ; Falls into <StartOptionRoms>.
.endproc

;; Looks for ROMs on other adapters, such as the fixed disk's, from $C8000 to $EFFFF, and lets each set itself up.
;; Also: ROM_SCAN (XTTR83)
.proc StartOptionRoms
    mov dx, $C800
    ;; Also: ROM_SCAN_1 (XTTR83)
    NextRom:
    mov ds, dx
    sub bx, bx
    mov ax, [bx]
.if VERSION >= 2
    cld                                 ; lets the bus settle
    cld
.else
    push bx                             ; lets the bus settle
    pop bx
.endif
    cmp ax, $AA55
    jnz Skip
    call StartRom
    jmps IsLast
.if VERSION = 1
    nop
.endif
    ;; Also: NEXT_ROM (XTTR83)
    Skip:
    add dx, $0080
    ;; Also: ARE_WE_DONE (XTTR83)
    IsLast:
    cmp dx, $F000
    jl NextRom
    pop ds
    ; Falls into <TestDiskette>.
.endproc

;; Tests the diskette controller and drive 0.
;; Also: F9 (XTTR83)
.proc TestDiskette
    mov al, [Equipment]
    and al, 1                           ; switch 1 on: no such test
    jz SetBuffer::EmptyBuffer

    ; Let the controller interrupt, and reset it.
    ;; Also: F10 (XTTR83)
    StartDiskettes:
    mov dx, AdapterId
    in al, dx
    nop
    mov bx, $FFFF
    and al, $F8
    and byte [DriveKinds], ~MANY_RATES
    cmp al, $50                         ; an adapter that has several data rates
    jne ResetController
    or byte [DriveKinds], MANY_RATES
    ResetController:
    in al, InterruptMask
    and al, $BF
    out InterruptMask, al
    mov ah, 0
    mov dl, ah
    int $13
    test ah, $FF
    jnz DisketteError

    ; Start drive 0's motor, and give it time.
    mov dx, DisketteControl
    mov al, $1C                         ; drive 0's motor, interrupts and DMA on, and no reset
    out dx, al
    sub cx, cx
    ;; Also: F11 (XTTR83)
    Wait:
    loop Wait
    ;; Also: F12 (XTTR83)
    WaitMore:
    loop WaitMore
    ; Seek track 34, which goes to track 0 first.
    xor dx, dx
    mov ch, 34
    mov [DrivesAtHome], dl
    call MoveHead
    jnc Good
    ;; Also: F13 (XTTR83)
    DisketteError:
    mov si, DisketteMessage-ROM_BASE
    jmps MotorOff
    Good:
    xor si, si
    ;; Also: F14 (XTTR83)
    MotorOff:
    mov al, $0C                         ; motors off
    mov dx, DisketteControl
    out dx, al
    ; Falls into <SetBuffer>.
.endproc

;; Sets the keyboard's buffer and the time outs up, and tells how the tests went. After a fault with a message it
;; waits for F1.
;; Also: F15 (XTTR83)
.proc SetBuffer
    ; Find out what the drives are. A fault of the diskettes shows its message.
    call SetUpDiskettes
    jc ShowFault
    or si, si
    jz EmptyBuffer
    ShowFault:
    mov si, DisketteMessage-ROM_BASE
    call PrintMessage

    ; An empty buffer.
    EmptyBuffer:
    mov byte [InterruptSeen], 0
    mov si, KeyBuffer
    mov [KeyBufferHead], si
    mov [KeyBufferTail], si
    mov [KeyBufferStart], si
    add si, 32
    mov [KeyBufferEnd], si

    ; How long the services wait for the printers and the serial adapters.
    mov di, PrinterTimeouts
    push ds
    pop es
    mov ax, $1414
    stosw
    stosw
    mov ax, $0101
    stosw
    stosw
    in al, InterruptMask                ; the timer and the keyboard may interrupt
    and al, $FC
    out InterruptMask, al

    ; <PrintMessage> leaves a message's address in BP, which has been 0 since the test of memory.
    cmp bp, 0
    je TestsGood
    mov dx, 2                           ; two short beeps
    call ErrorBeeps
    mov si, ResumeMessage-ROM_BASE
    call PrintText
    ;; Also: ERR_WAIT (XTTR83)
    WaitForF1:
    mov ah, 0
    int $16
    cmp ah, F1_KEY
    jne WaitForF1
    jmps FindPorts
.if VERSION = 1
    nop
.endif
    ;; Also: F15A_0 (XTTR83)
    TestsGood:
    cmp byte [FactoryTest], 1
    je FindPorts
    mov dx, 1                           ; one short beep: the tests are over
    call ErrorBeeps
    ; Falls into <FindPorts>.
.endproc

;; Looks for printers, serial adapters and the game adapter, and starts the system.
;; Also: F15A (XTTR83)
.proc FindPorts
    mov al, [Equipment]
    and al, 1
    jnz ClearScreen
    jmp TestProcessor                   ; switch 1 on: once more
    ;; Also: F15B (XTTR83)
    ClearScreen:
    sub ah, ah
    mov al, [DisplayMode]
    int $10

    ; A printer's port gives back what was written to it.
    ;; Also: F15C (XTTR83)
    FindPrinters:
    mov bp, PossiblePrinters-ROM_BASE
    mov si, 0
    ;; Also: F16 (XTTR83)
    NextPrinter:
    cs
    mov dx, [bp+0]
    mov al, $AA
    out dx, al
    push ds                             ; lets the bus settle
    in al, dx
    pop ds
    cmp al, $AA
    jne NoPrinter
    mov [si+8], dx                      ; <PrinterPorts>: the ports that are there, first ones first
    inc si
    inc si
    ;; Also: F17 (XTTR83)
    NoPrinter:
    inc bp
    inc bp
    cmp bp, PossiblePrintersEnd-ROM_BASE
    jne NextPrinter

    ; A serial adapter has zeros in the high bits of its register of interrupts.
    mov bx, SerialPorts
    mov dx, $03FA
    in al, dx
    test al, $F8
    jnz SecondSerial
    mov word [bx], $03F8
    inc bx
    inc bx
    ;; Also: F18 (XTTR83)
    SecondSerial:
    mov dx, $02FA
    in al, dx
    test al, $F8
    jnz SetEquipment
    mov word [bx], $02F8
    inc bx
    inc bx

    ; SI is twice the number of printers, and BX twice the number of serial adapters.
    ;; Also: F19 (XTTR83)
    SetEquipment:
    mov ax, si
    mov cl, 3                           ; to bits 14 and 15
    ror al, cl
    or al, bl
    mov [Equipment+1], al
    mov dx, GamePort
    in al, dx
    nop
    nop
    nop
    test al, $0F                        ; its sticks' bits are 0 until they are asked for
    jnz AllowMemoryErrors
    or byte [Equipment+1], 16

    ; Clear what the parity checks have found so far, and let memory errors interrupt from now on.
    ;; Also: F20 (XTTR83)
    AllowMemoryErrors:
    in al, BoardControl
    or al, $30
    out BoardControl, al
    and al, $CF
    out BoardControl, al
    mov al, $80
    out NmiMask, al
    ;; Also: F21 (XTTR83)
    StartSystem:
    int $19
.endproc

    .res $FE6F2-*, $CC
