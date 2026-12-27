; retrocore: style=strict

;; Starting an IBM PC, in the BIOS of October 27, 1982: the tests of the board, and what the services need set up.

;; The ROM's part number and the copyright.
Copyright:
    .byte "1501476 COPR. IBM 1982"

;; Where <ChecksumRom> returns to in <TestRom>, before there is memory for a stack.
;; Also: C1 (PCTR83)
ChecksumReturn:
    .word TestDma-ROM_BASE

;; Tests 16K of memory: fills it, and goes over it five times, down and up by turns, reading what the last pass wrote
;; and writing something else. The bytes are $AA, $55, $FF, 1 and at last 0.
;; In: DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error
;; Also: STGTST (PCTR83)
.proc TestMemory16K
    mov cx, $4000
    ; Falls into <TestMemory>.
.endproc

;; Tests memory, as <TestMemory16K> does.
;; In: CX = the number of bytes, DS = the memory's segment, ES = the same
;; Out: zero = set when it is good, AL = the bits that were wrong, or 0 after a parity error
;; Also: STGTST_CNT (PCTR83)
.proc TestMemory
    cld
    mov bx, cx
    mov ax, $AAAA                       ; AH = what to read next; AL = the same, to fill with
    mov dx, $FF55                       ; DL and DH = what to write next, and after that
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
    mov al, dl
    stosb
    loop NextByte
    and ah, ah                          ; it read 0, which ends the test
    jz CheckParity

    ; The byte just written is the one to read next.
    mov ah, al
    xchg dh, dl
    and ah, ah                          ; not yet 0
    jnz PassUp
    mov dl, ah                          ; the last pass writes 0 again
    jmps PassDown

    ; The pass that ends below 0 goes up again, and one that ends above the memory goes down.
    PassUp:
    cld
    inc di
    jz Pass                             ; the last pass went down
    dec di
    mov dx, 1                           ; 1 to write, then 0
    jmps PassDown
    CheckParity:
    in al, BoardStatus
    and al, $C0                         ; the parity errors
    mov al, 0
    Done:
    cld
    ret
    .res $FE05B-*, $FF
.endproc

;; Starts the machine: the 8088 comes here from <PowerOn>, and Ctrl, Alt and Del from <KeyboardInterrupt>. There is no
;; stack yet. A fault that a test finds before the display and the speaker work halts the machine.
;;
;; This part tests the flags and the registers.
;; Also: START (PCTR83), RESET (PCTR83)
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
    jmps WriteRegisters
    CheckZeros:
    or ax, di                           ; AX and DI are both 0
    jz TestRom
    ;; Also: ERR01 (PCTR83)
    Halt:
    hlt
.endproc

;; Turns off what might disturb the tests, and adds up this ROM's bytes.
;; Also: C10 (PCTR83)
.proc TestRom
    ; The parity checks' interrupt, and the display adapters. AL = 0.
    out NmiMask, al
    out DmaPage1, al
    mov dx, ColorMode
    out dx, al
    inc al                              ; the monochrome adapter's high resolution bit stays on
    mov dl, $B8
    out dx, al
    mov al, $99                         ; A and C in, and B out
    out BoardModes, al
    mov al, $FC                         ; no parity checks, and the motor off
    out BoardControl, al

    ; The checksum's return address is in this ROM, as there is no memory for a stack yet.
    mov ax, cs
    mov ss, ax
    mov ds, ax
    mov bh, $E0
    ; BX = $E000, as BL is 0.
    mov sp, ChecksumReturn-ROM_BASE
    jmp ChecksumRom
.endproc

;; Tests the timer's counter 1 and the DMA controller, and starts the refresh of the memory, which takes both.
;; Also: C11 (PCTR83)
.proc TestDma
    jne TestProcessor::Halt
    mov al, 4                           ; the DMA controller off
    out DmaCommand, al

    ; Counter 1 counts down from 256: each of its bits has to be 1 at some time. BL and CX are 0 from the checksum.
    mov al, $54
    out TimerControl, al
    mov al, cl
    out Timer1, al
    WaitForOnes:
    mov al, $40
    out TimerControl, al
    cmp bl, $FF                         ; every bit has been
    je AllOnes
    in al, Timer1
    or bl, al
    loop WaitForOnes
    hlt

    ; And then each has to be 0.
    AllOnes:
    mov al, bl
    sub cx, cx
    out Timer1, al
    WaitForZeros:
    mov al, $40
    out TimerControl, al
    nop
    nop
    in al, Timer1
    and bl, al
    jz TestRegisters
    loop WaitForZeros
    hlt

    ; Ask for a refresh every 15 microseconds.
    TestRegisters:
    mov al, 18                          ; 18/1,193,182 of a second
    out Timer1, al
    out DmaReset, al

    ; Write to the addresses and counts of all four channels, and read them back: all ones, then zeros.
    mov al, $FF
    NextPattern:
    mov bl, al
    mov bh, al
    mov cx, 8
    sub dx, dx
    NextRegister:
    out dx, al                          ; the low byte
    push ax                             ; only to let time go by
    out dx, al                          ; the high byte
    mov ax, $0101
    in al, dx
    mov ah, al
    in al, dx
    cmp bx, ax
    je RegisterGood
    hlt
    RegisterGood:
    inc dx
    loop NextRegister
    inc al
    jz NextPattern

    ; Channel 0 reads 64K without end, one byte for each of the timer's requests. That refreshes the memory.
    mov ds, bx
    mov es, bx
    mov al, $FF
    out DmaCount0, al
    push ax
    out DmaCount0, al
    mov dl, $0B
    mov al, $58                         ; channel 0, one read at a time, starting over at its end
    out dx, al
    mov al, 0                           ; the controller on
    out DmaCommand, al
    push ax
    out DmaMask, al                     ; channel 0 on

    ; The other channels move one byte at a time too. CH is 0.
    mov cl, 3
    mov al, $41                         ; a verify, on channel 1
    NextChannel:
    out dx, al
    inc al
    loop NextChannel
    ; Falls into <TestLowMemory>.
.endproc

;; Tests the first 16K of memory, but not after a warm start. <ClearMemory> then clears the memory, whose
;; parity bits are random until then.
.proc TestLowMemory
    ; Turn the expansion unit on, and see whether this is a warm start, which skips the test.
    mov dx, ExpansionEnable
    mov al, 1
    out dx, al
    mov bp, [BIOS_DATA*16+RestartFlag]
    cmp bp, WARM_START
    je ClearMemory::ClearBoard
    mov sp, ClearReturn-ROM_BASE        ; <TestMemory16K> returns to <ClearMemory>
    nop
    jmp TestMemory16K
.endproc

;; Clears the board's memory, and then the memory on the expansion bus when that is 256K or more.
;; Also: C24 (PCTR83)
.proc ClearMemory
    je ClearBoard                       ; good memory
    hlt

    ; Bits 2 and 3 of the switches have the board's memory: 16K, 32K, 48K or 64K.
    ClearBoard:
    sub di, di
    in al, KeyboardData
    and al, $0C
    add al, 4
    mov cl, 12
    shl ax, cl                          ; 64K makes this 0, and the loop then goes round 65,536 times
    mov cx, ax
    cld
    ClearByte:
    stosb
    loop ClearByte
    mov [BIOS_DATA*16+RestartFlag], bp  ; it was just cleared

    ; The memory on the bus is in five switches: bit 0 of the port has the highest, and then bits 0 to 3 have the rest.
    mov al, $F8
    out BoardControl, al
    in al, BoardStatus
    and al, %00000001
    mov cl, 12

    ; Bit 0 goes to bit 12, bit 4 of AH. With less than 64K on the board AH isn't 0 before, and what it has goes to bits
    ; 2 and 3, which adds to the memory that the switches tell of.
    rol ax, cl
    mov al, $FC
    out BoardControl, al
    in al, BoardStatus
    and al, $0F
    or al, ah
    mov bl, al                          ; blocks of 32K
    mov ah, 32
    mul ah
    mov [BIOS_DATA*16+AddedMemory], ax
    jz StartInterrupts                  ; MUL sets zero by the high byte, so less than 256K isn't cleared
    mov dx, $1000
    mov ah, al
    mov al, 0

    ; Clear 32K at a time.
    ClearBlock:
    mov es, dx
    mov cx, $8000
    sub di, di
    rep
    stosb
    add dx, $0800
    dec bl
    jnz ClearBlock
    ; Falls into <StartInterrupts>.
.endproc

;; Sets up the interrupt controller and a stack. If the keyboard's plug has the factory's test device, runs the program
;; that it sends.
;; Also: C21 (PCTR83)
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

    ; The stack that the startup uses. ES = 0.
    mov ax, STARTUP_STACK
    mov ss, ax
    mov sp, STARTUP_STACK_TOP
    cmp bp, WARM_START                  ; a warm start doesn't ask the keyboard's plug
    je TestInterrupts

    ; A factory's test device answers the keyboard's reset with $65, and then sends 255 bytes, which go from address 0.
    sub di, di
    mov ds, di
    mov bx, $0024
    mov word [bx], UnexpectedInterrupt-ROM_BASE
    inc bx
    inc bx
    mov [bx], cs
    call ResetKeyboard                  ; BL = the first scan code
    cmp bl, $65
    jnz TestInterrupts
    mov dl, 255
    NextProgramByte:
    call ReadScanCode
    mov al, bl
    stosb
    dec dl
    jnz NextProgramByte
    int $3E                             ; the program's own vector
    ; Falls into <TestInterrupts>.
.endproc

;; Points the first 32 interrupts at <UnexpectedInterrupt>, and tests the interrupt controller.
;; Also: C25 (PCTR83)
.proc TestInterrupts
    ; ES and DI are 0, where the vectors are.
    mov cx, 32
    sub di, di
    NextVector:
    mov ax, UnexpectedInterrupt-ROM_BASE
    stosw
    mov ax, cs
    stosw
    loop NextVector

    ; Two that the table for interrupts 8 to $1F doesn't have, and the segment of Cassette BASIC.
    mov word [NmiVector], NmiInterrupt-ROM_BASE
    mov word [PrintScreenVector], PrintScreen-ROM_BASE
    mov word [BasicVector+2], $F600

    ; The mask has to hold zeros and ones.
    mov dx, InterruptMask
    mov al, 0
    out dx, al
    in al, dx
    or al, al
    jnz BoardError
    mov al, $FF
    out dx, al
    in al, dx
    add al, 1
    jnz BoardError
    xor ah, ah                          ; <UnexpectedInterrupt> sets it to 1
    sti

    ; With all of them masked, none may come.
    sub cx, cx
    Wait:
    loop Wait
    WaitMore:
    loop WaitMore
    or ah, ah                           ; no interrupt came
    jz TestTimer

    ; One long beep, and one short.
    BoardError:
    mov dx, $0101
    call ErrorBeeps
    cli
    hlt
.endproc

;; Tests that the timer's counter 0 is neither too slow nor too fast, and starts the time of day.
;; Also: D7 (PCTR83)
.proc TestTimer
    ; Let the timer through, and have counter 0 count down from 22, once.
    mov al, $FE
    out dx, al
    mov al, %00010000                   ; counter 0, its low byte alone, once
    out TimerControl, al
    mov cx, $0016                       ; as many times round the loop as well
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
    mov ax, $00FE                       ; AH = 0: no interrupt yet
    out dx, al
    WaitWithoutTick:
    test ah, $FF
    jnz TestInterrupts::BoardError
    loop WaitWithoutTick

    ; The vectors of the services, from interrupt $10 on. Their segment is the BIOS's already.
    push ds
    mov di, DisplayVector
    push cs
    pop ds
    ; The table has two bytes for each interrupt.
    mov si, VectorTable-ROM_BASE+16
    nop
    mov cx, 16
    mov al, $FF
    out dx, al

    ; Counter 0 divides by 65,536, which gives 18.2 interrupts a second.
    mov al, $36
    out TimerControl, al
    mov al, 0
    out Timer0, al
    NextVector:
    movsw
    inc di
    inc di
    loop NextVector
    out Timer0, al                      ; the count's high byte
    pop ds

    ; A keyboard answers its reset with $AA.
    call ResetKeyboard
    cmp bl, $AA
    je ReadSwitches

    ; Without one, see whether the factory's plug pulls the keyboard's data low. Then the tests run for ever.
    mov al, $3C                         ; the keyboard's clock low
    out BoardControl, al
    nop
    nop
    in al, KeyboardData
    and al, $FF                         ; a 1 came in, so there is no such plug
    jnz KeyboardOn
    inc byte [BIOS_DATA*16+FactoryTest]
    mov word [TimerVector], BlinkInterrupt-ROM_BASE ; a light that blinks
    mov al, $FE
    out InterruptMask, al
    KeyboardOn:
    mov al, $CC                         ; its clock on, its data cleared
    out BoardControl, al
    ; Falls into <ReadSwitches>.
.endproc

;; Reads the switches, and takes the display that they tell of.
;; Also: E6 (PCTR83)
.proc ReadSwitches
    in al, KeyboardData
    mov ah, 0
    mov [BIOS_DATA*16+Equipment], ax
    and al, $30                         ; the display's switches
    jnz TestDisplay
    mov word [DisplayVector], DoNothing-ROM_BASE ; there is none, so its services do nothing
    jmp StartDisplayRoms
    .res $FE2C3-*, $FF
.endproc

;; Interrupt 2: shows a memory's parity error, and halts. The memory on the board and the memory on the expansion bus
;; have a message each.
;; Keeps: AX
;; Also: NMI_INT (PCTR83)
.proc NmiInterrupt
    push ax
    in al, BoardStatus
    test al, $C0                        ; either of them
    jz Done                             ; neither, so it is not the memory
    mov si, ExpansionParityMessage-ROM_BASE
    nop
    test al, $40
    jnz Show
    mov si, BoardParityMessage-ROM_BASE
    nop
    Show:
    sub ax, ax                          ; mode 0, which <SetMode> makes 7 for the monochrome adapter
    int $10
    call PrintMessage
    cli
    hlt
    Done:
    pop ax
    iret
.endproc

;; Tests the display adapter: its memory, and that its two status bits come and go.
;; In: AL = the display's switches, bits 4 and 5, AH = 0
;; Also: E7 (PCTR83)
.proc TestDisplay
    cmp al, $30
    je SetMode                          ; the monochrome adapter
    inc ah
    cmp al, $20
    jne SetMode
    mov ah, 3                           ; the color adapter with 80 columns, else 40
    SetMode:
    xchg ah, al
    push ax

    ; AH has the switches from here on, and is on the stack as well.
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
    mov bh, $B8                         ; $B800
    mov dl, $D8                         ; <ColorMode>
    mov ch, $40                         ; 16K
    dec al
    TestDisplayMemory:
    out dx, al                          ; the display off for the test
    cmp bp, WARM_START
    mov es, bx
    je ShowBar                          ; a warm start
    mov ds, bx
    call TestMemory
    jne DisplayError

    ; Show 40 blanks in reverse, so that there is something to see.
    ShowBar:
    pop ax
    push ax
    mov ah, 0
    int $10
    mov ax, $7020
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
    ; MOV leaves the flags as they are.
    mov dx, MonochromeStatus
    je TestStatus
    mov dl, $DA                         ; <ColorStatus>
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
    jmps DisplayError
    IsOn:
    sub cx, cx
    WaitForOff:
    in al, dx
    and al, ah
    jz IsOff
    loop WaitForOff

    ; One long beep, and two short.
    DisplayError:
    mov dx, $0102
    call ErrorBeeps
    jmps ShowCursor
    IsOff:
    mov cl, 3
    shr ah, cl                          ; bit 0, and then no bit
    jnz NextBit

    ; Set the mode again, which clears the screen.
    ShowCursor:
    pop ax
    mov ah, 0
    int $10
    ; Falls into <StartDisplayRoms>.
.endproc

;; Looks for ROMs on display adapters, from $C0000 to $C7FFF, and lets each set itself up.
;; Also: E18_1 (PCTR83)
.proc StartDisplayRoms
    mov dx, $C000
    NextRom:
    mov ds, dx
    sub bx, bx
    mov ax, [bx]
    push bx                             ; gives the bus time to settle
    pop bx
    cmp ax, $AA55                       ; how each such ROM starts
    jnz Skip
    call StartRom
    jmps IsLast
    Skip:
    add dx, $0080                       ; 2K on
    IsLast:
    cmp dx, $C800
    jl NextRom
    ; Falls into <TestExpansionUnit>.
.endproc

;; Tests the bus to an expansion unit, if there is one.
;; Also: EXP_IO (PCTR83)
.proc TestExpansionUnit
    ; The latch has to give back $55, and then $AA. BX is not needed.
    mov dx, ExpansionData
    mov ax, $5555
    out dx, al
    mov al, 1                           ; something else on the bus meanwhile
    in al, dx
    cmp al, ah
    jne TestAddedMemory
    not ax
    out dx, al
    mov al, 1
    in al, dx
    cmp al, ah
    jne TestAddedMemory

    ; Write to $FAAAA, a ROM, which only puts that address on the bus, and see what the unit saw. Then the same with
    ; $F5555.
    ;; Also: EXP1 (PCTR83)
    NextPattern:
    mov bx, ax
    mov dx, ExpansionBus
    cs
    mov [bx], al
    out dx, al
    nop
    in al, dx
    cmp al, bh                          ; the data
    jne ExpansionError
    inc dx
    in al, dx
    cmp al, ah                          ; the address's high byte
    jne ExpansionError
    inc dx
    in al, dx
    cmp al, ah                          ; its low byte
    jne ExpansionError
    not ax
    cmp al, $AA                         ; $AA the second time
    je TestAddedMemory
    jmps NextPattern
    ;; Also: EXP_ERR (PCTR83)
    ExpansionError:
    mov si, ExpansionMessage-ROM_BASE
    nop
    call PrintMessage
    ; Falls into <TestAddedMemory>.
.endproc

;; Works out the memory's size from the switches, and tests what is above the first 16K, unless this is a warm start.
;; Also: E19 (PCTR83)
.proc TestAddedMemory
    call SetDataSegment

    ; Bits 2 and 3 have the board's memory, from 16K in steps of 16K.
    mov al, [Equipment]
    and al, $0C
    mov ah, 4
    mul ah
    add al, 16
    mov dx, ax
    mov bx, ax

    ; The memory on the bus only counts when the board is full.
    mov ax, [AddedMemory]
    cmp bx, 64                          ; 64K
    je HaveSize
    sub ax, ax
    HaveSize:
    add ax, bx
    mov [MemorySize], ax
    cmp bp, WARM_START
    push ds                             ; for <TestKeyboard>, and leaves the flags
    je TestKeyboard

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
    call PrintByte
    mov al, ch
    call PrintByte
    mov si, MemoryMessage-ROM_BASE
    nop
    call PrintMessage
    jmps TestKeyboard

    ; The board's memory is done. The bus's starts at 64K, and goes by DX and CX from 0 again.
    TestExpansion:
    pop ds
    push ds
    mov dx, [AddedMemory]
    or dx, dx
    jz TestKeyboard
    mov cx, 0
    cmp bx, $1000
    ja TestKeyboard                     ; it is done as well
    mov bx, $1000
    jmps NextBlock
.endproc

;; Tests the keyboard, and sets the hardware's interrupts up.
;; Also: TST12 (PCTR83)
.proc TestKeyboard
    pop ds
    cmp byte [FactoryTest], 1           ; the factory's tests have no keyboard
    je SetVectors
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
    call PrintByte                      ; which key
    KeyboardError:
    mov si, KeyboardMessage-ROM_BASE
    nop
    call PrintMessage

    ; The hardware's interrupts, 8 to 15.
    SetVectors:
    sub ax, ax
    mov es, ax
    mov cx, 8
    push ds
    push cs
    pop ds
    mov si, VectorTable-ROM_BASE
    nop
    mov di, TimerVector
    NextVector:
    movsw
    inc di
    inc di
    loop NextVector
    ; Falls into <TestCassette>.
.endproc

;; Tests the cassette's circuits: with the motor off, its output comes back to its input, where the length of a pulse is
;; measured.
;; Also: TST13 (PCTR83)
.proc TestCassette
    pop ds
    push ds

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
    jnc StartOptionRoms
    CassetteError:
    mov si, CassetteMessage-ROM_BASE
    nop
    call PrintMessage
    ; Falls into <StartOptionRoms>.
.endproc

;; Looks for ROMs on other adapters, from $C8000 to $F5FFF, and lets each set itself up.
;; Also: ROM_SCAN (PCTR83)
.proc StartOptionRoms
    mov dx, $C800
    ;; Also: ROM_SCAN_1 (PCTR83)
    NextRom:
    mov ds, dx
    sub bx, bx
    mov ax, [bx]
    cmp ax, $AA55
    jnz Skip
    call StartRom
    jmps IsLast
    ;; Also: NEXT_ROM (PCTR83)
    Skip:
    add dx, $0080
    ;; Also: ARE_WE_DONE (PCTR83)
    IsLast:
    cmp dx, $F600
    jl NextRom
    jmps TestBasicRoms
    nop
    ; Falls into <TestBasicRoms>.
.endproc

;; Adds up the bytes of Cassette BASIC's four ROMs.
;; In: DX = $F600, their segment
;; Also: BASE_ROM_CHK (PCTR83)
.proc TestBasicRoms
    NextRom:
    sub bx, bx
    mov ds, dx
    call ChecksumRom
    je RomGood                          ; their sum is 0
    call RomError
    RomGood:
    add dh, 2
    cmp dh, $FE                         ; the end of the fourth
    jnz NextRom
    pop ds
    ; Falls into <TestDiskette>.
.endproc

;; Tests the diskette controller and drive 0, if the switches say that there are drives.
;; Also: F9 (PCTR83)
.proc TestDiskette
    mov al, [Equipment]
    test al, 1                          ; are there drives?
    jnz HasDrives
    cmp byte [FactoryTest], 1           ; the factory's tests start over
    jne FindPorts
    jmp TestProcessor

    ; Let the controller interrupt, and reset it.
    HasDrives:
    in al, InterruptMask
    and al, $BF
    out InterruptMask, al
    mov ah, 0
    mov dl, ah
    int $13
    jc DisketteError

    ; Start drive 0's motor, and give it time.
    mov dx, DisketteControl
    push dx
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
    nop
    call PrintMessage
    MotorOff:
    mov al, $0C                         ; motors off
    pop dx                              ; after a failed reset this is no port, but what lay above
    out dx, al
    ; Falls into <FindPorts>.
.endproc

;; Sets the keyboard's buffer up, looks for printers, serial adapters and the game adapter, and starts the system.
;; Also: F15A (PCTR83)
.proc FindPorts
    ; An empty buffer.
    mov si, KeyBuffer
    mov [KeyBufferHead], si
    mov [KeyBufferTail], si
    mov [KeyBufferStart], si
    add si, 32
    mov [KeyBufferEnd], si
    in al, InterruptMask                ; the timer and the keyboard may interrupt
    and al, $FC
    out InterruptMask, al

    ; A printer's port gives back what was written to it.
    mov bp, PossiblePrinters-ROM_BASE
    nop
    sub si, si
    NextPrinter:
    cs
    mov dx, [bp+0]
    mov al, $AA
    out dx, al
    push dx                             ; lets the bus settle
    in al, dx
    pop dx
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
    sub bx, bx
    mov dx, $03FA
    in al, dx
    test al, $F8
    jnz SecondSerial
    mov word [bx], $03F8                ; <SerialPorts>
    inc bx
    inc bx
    SecondSerial:
    mov dh, 2                           ; $02FA
    in al, dx
    test al, $F8
    jnz SetEquipment
    mov word [bx], $02F8
    inc bx
    inc bx

    ; SI is twice the number of printers, and BX twice the number of serial adapters.
    SetEquipment:
    mov ax, si
    mov cl, 3                           ; to bits 14 and 15
    ror al, cl
    or al, bl
    mov [Equipment+1], al
    mov dl, 1                           ; <GamePort>
    in al, dx
    test al, $0F                        ; its sticks' bits are 0 until they are asked for
    jnz SetTimeouts
    or byte [Equipment+1], 16

    ; How long the services wait for the printers and the serial adapters.
    SetTimeouts:
    push ds
    pop es
    mov di, PrinterTimeouts
    mov ax, $1414
    stosw
    stosw
    mov ax, $0101
    stosw
    stosw
    mov al, $80                         ; memory errors interrupt from now on
    out NmiMask, al
    cmp byte [FactoryTest], 1
    je StartSystem
    mov dx, 1                           ; one short beep: the tests are over
    call ErrorBeeps
    StartSystem:
    int $19
.endproc
