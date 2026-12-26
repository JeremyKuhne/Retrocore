; retrocore: style=strict

;; The first tests of an IBM PC AT, in the BIOS of January 10, 1984: the processor, what the board can't do without, the
;; first 64K of memory, the memory's size, and the display.

;; The part numbers and the copyright: for each of the two ROMs, as a program reads them, and then twice over, so that
;; each ROM has it in full.
Copyright:
    .byte "66118811002289  CCOOPPRR..  IIBBMM  11998844"

;; Loads a program that the factory's device sends in place of a keyboard, and runs it: two bytes with its length, the
;; low one first, and the program, to <FactoryProgram>.
;; Also: MFG_BOOT (PCAT86)
.proc RunFactoryProgram
    ; Only the factory's device, which answers for the keyboard, gets here. It sends a program's length and the
    ; program.
    cli
    mov ah, A20_OFF
    call SetA20
    sub ax, ax
    mov es, ax
    mov cx, 8
    push cs
    pop ds
    mov si, VectorTable-ROM_BASE
    mov di, TimerVector
    ;; Also: MFG_B (PCAT84)
    NextVector:
    movsw                               ; the offset, before a segment that stays
    inc di
    inc di
    loop NextVector
    sub ax, ax
    mov es, ax
    mov cx, 8
    push cs
    pop ds
    mov si, SecondVectorTable-ROM_BASE
    mov di, SecondInterruptsVector
    ;; Also: MFG_C (PCAT84)
    NextSecondVector:
    movsw
    inc di
    inc di
    loop NextSecondVector
    sub ax, ax
    mov ds, ax
    mov es, ax
    mov word [NmiVector], OldNmi-ROM_BASE
    mov word [PrintScreenVector], OldPrintScreen-ROM_BASE
    mov word [BasicVector+2], $F600
    mov al, $60                         ; the keyboard's lock without effect, and interrupts
    call SendToController
    mov al, %00001001
    out KeyboardData, al
    call ReadFactoryByte
    mov bh, al                          ; the length
    call ReadFactoryByte
    mov ch, al
    mov cl, bh
    cld
    mov di, $0500
    ;; Also: MFG_1 (PCAT84)
    NextFactoryByte:
    in al, KeyboardController
    test al, OUTPUT_FULL
    jz NextFactoryByte
    in al, KeyboardData
    stosb
    out Checkpoint, al                  ; each byte shows at <Checkpoint>
    loop NextFactoryByte
    jmpf 0:FactoryProgram
.endproc

;; Waits for a byte from the factory's device.
;; Out: AL = the byte
;; Also: MFG_2 (PCAT84)
.proc ReadFactoryByte
    in al, KeyboardController
    test al, OUTPUT_FULL
    loope ReadFactoryByte
    in al, KeyboardData
    ret
.endproc

;; Starts the machine: the 80286 comes here from <PowerOn>, and so does Ctrl, Alt and Del. There is no stack yet. A
;; fault that a test finds before the display and the speaker work halts the machine. Each test writes its number to
;; <Checkpoint> first, for a card with lights.
;;
;; This part tests the flags.
;; Also: START_1 (PCAT86)
.proc TestProcessor
    cli
    mov ah, $D5

    ; AH = $D5 sets the sign, zero, auxiliary carry, parity and carry flags. See that each is.
    sahf
    jnc Halt
    jnz Halt
    jnp Halt
    jns Halt

    ; The auxiliary carry has no jump of its own.
    lahf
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
    jmps ResumeAfterReset
    nop
    ;; Also: ERR02 (PCAT86)
    Halt:
    jmp TestRegisters::Halt
.endproc

;; Finds out why the 80286 was reset, as only a reset ends its protected mode. After the power came on, all the tests
;; follow. Otherwise the clock's memory has in <CmosShutdown> which place of <AfterShutdown> to go on at.
;; Also: C7A (PCAT86)
.proc ResumeAfterReset
    mov ax, BIOS_DATA
    mov ds, ax
    in al, KeyboardController           ; 0 until the controller has tested itself
    test al, SYSTEM_TESTED
    jnz WasReset
    jmp TestRegisters
    ; Read why, into AH. After a move of a block and after shutdown 10 the interrupts are to go on as they were.
    WasReset:
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg al, ah
    cmp ah, 9                           ; no such reason
    jz ClearReason

    ; Set the interrupt controllers up again: edge triggered, two of them, vectors from $08 and $70, the second at
    ; input 2 of the first, 8086 mode, and all interrupts held off.
    sub al, al
    out MathReset, al                   ; reset the 80287
    mov al, $11
    out InterruptControl, al
    jmps *+2
    mov al, 8
    out InterruptMask, al
    jmps *+2
    mov al, 4
    out InterruptMask, al
    jmps *+2
    mov al, 1
    out InterruptMask, al
    jmps *+2
    mov al, $FF
    out InterruptMask, al
    mov al, $11
    out SecondInterruptControl, al
    jmps *+2
    mov al, FIRST_SECOND_INTERRUPT
    out SecondInterruptMask, al
    mov al, 2
    jmps *+2
    out SecondInterruptMask, al
    jmps *+2
    mov al, 1
    out SecondInterruptMask, al
    jmps *+2
    mov al, $FF
    out SecondInterruptMask, al

    ; The next reset is an ordinary one, unless a program writes the byte again. AH = 0 and AL = the reason.
    ClearReason:
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    jmps *+2
    sub al, al
    out CmosData, al
    xchg ah, al
    cmp al, $0A
    ja ToRegisterTest

    ; Go on at that entry of the table, with the startup's stack.
    mov si, AfterShutdown-ROM_BASE
    add si, ax
    add si, ax
    cs
    mov bx, [si]
    cli
    mov ax, STARTUP_STACK
    mov ss, ax
    mov sp, STARTUP_STACK_TOP
    sti
    jmp bx
.endproc

;; Where to go on after a reset, by the number in <CmosShutdown>.
;;
;; - 0: an ordinary start.
;; - 1: the size of the memory is known.
;; - 2 and 3: the test of the memory ended, or failed.
;; - 4: start the system from a disk.
;; - 5: a program's own place, at <FarPointer>, with the keyboard's byte read and its interrupt ended.
;; - 6, 7 and 8: a test of the protected mode ended, failed, or failed in <SizeMemory>.
;; - 9: <MoveBlock> is done.
;; - 10: a program's own place, as for 5, with nothing done before.
;; Also: BRANCH (PCAT86)
AfterShutdown:
    .word $016E
    .word ChooseDisplay-ROM_BASE
    .word EndMemoryTest-ROM_BASE
    .word ReportMemoryError-ROM_BASE
    .word StartSystem-ROM_BASE
    .word ResumeProgramAfterInterrupt-ROM_BASE
    .word ClearCheckResults-ROM_BASE
    .word ReportProtectedError-ROM_BASE
    .word SizeMemory::HaltAfterFailure-ROM_BASE
    .word MoveBlock::MovedBlock-ROM_BASE
    .word ResumeProgram-ROM_BASE

;; Shutdown 0: starts over, with all the tests.
.proc ToRegisterTest
    jmps TestRegisters

    ; Take the keyboard's byte, if any.
    nop
    ; Falls into <ResumeProgramAfterInterrupt>.
.endproc

;; Shutdown 5: ends the keyboard's interrupt, and goes on where <FarPointer> says.
;; Also: SHUT5 (PCAT86)
.proc ResumeProgramAfterInterrupt
    in al, KeyboardController
    test al, OUTPUT_FULL
    jz HaveByte
    in al, KeyboardData                 ; takes the keyboard's byte
    ;; Also: SHUT5B (PCAT84)
    HaveByte:
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    ; Falls into <ResumeProgram>.
.endproc

;; Shutdown 10: goes on where <FarPointer> says.
;; Also: SHUTA (PCAT86)
.proc ResumeProgram
    jmpf [FarPointer]
.endproc

;; Passes all ones through every register, and then all zeros. CS is left out.
;; Also: C7 (PCAT84)
.proc TestRegisters
    mov al, 1
    out Checkpoint, al
    mov ax, $FFFF
    stc
    jnc Halt
    ;; Also: C8 (PCAT86)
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
    ;; Also: C9 (PCAT86)
    CheckZeros:
    or ax, di                           ; AX and DI are both 0
    jz TestRom
    ;; Also: ERR01 (PCAT86)
    Halt:
    hlt
.endproc

;; Turns off what might disturb the tests, and adds up the bytes of the ROMs.
;; Also: C10A (PCAT86)
.proc TestRom
    ; The clock's interrupts off, and any that came forgotten.
    mov al, ClockStatusB+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg al, ah
    and ah, 7
    mov al, ClockStatusB+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    out CmosData, al
    jmps *+2
    mov al, ClockStatusB+NMI_OFF+1      ; clears it
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    mov ax, BIOS_DATA
    mov ds, ax
    cmp word [RestartFlag], $1234       ; after a restart the parity checks are off already
    jz NoParityChecks
    sub al, al

    ; Both displays off, and the colors of an Enhanced Graphics Adapter. A read of the status first makes its port $3C0
    ; take the number of a register.
    mov dx, ColorMode
    out dx, al
    inc al
    mov dl, $B8
    out dx, al
    ;; Also: SFT_RST (PCAT84)
    NoParityChecks:
    mov al, %11111100                   ; no parity checks and no sound
    out BoardControl, al
    mov al, 2
    out Checkpoint, al

    ; Move a bit through the shutdown byte: 1 to $80, and then 0 with the bit in the carry.
    mov cx, 9
    mov ah, 1
    NextShutdownBit:
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    mov al, ah
    jmps *+2
    out CmosData, al
    mov al, CmosShutdown+NMI_OFF
    jmps *+2
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp al, ah
    jnz TestRegisters::Halt
    rcl ah, 1
    loop NextShutdownBit
    ;; Also: C10 (PCAT86)
    ShutdownByteGood:
    mov al, 3
    out Checkpoint, al
    mov ax, cs
    mov ss, ax
    mov ds, ax
    mov bx, 0
    mov sp, ChecksumReturn-ROM_BASE     ; in the ROM, as the memory isn't tested
    jmp ChecksumRom

    ; The sum of all 64K has to be 0.
    ;; Also: C11 (PCAT86)
    HaveSum:
    jz TestShutdownByte
    hlt
    TestShutdownByte:
.endproc

;; Tests the timer's counter 1, which asks for the memory's refresh: that each bit of its count is 1 at some time, and 0
;; at some time.
.proc TestTimer1
    mov ax, BIOS_DATA
    mov ds, ax
    mov al, 4
    out Checkpoint, al
    out DmaCommand, al                  ; bit 2 turns the DMA controllers off
    out SecondDmaCommand, al
    mov dx, [RestartFlag]               ; the memory may lose it while there is no refresh
    mov al, $54                         ; it divides, by a low byte alone
    out TimerControl, al
    jmps *+2
    mov al, cl                          ; from 0, which counts as 256
    out Timer1, al
    mov bh, 5                           ; tries, of 65,536 reads each after the first
    ;; Also: C12 (PCAT86)
    WaitForOnes:
    mov al, $40                         ; hold the count to be read
    jmps *+2
    out TimerControl, al
    cmp bl, $FF                         ; each bit was 1
    je AllOnes
    in al, Timer1
    or bl, al
    loop WaitForOnes
    dec bh
    jnz WaitForOnes
    hlt
    ;; Also: C13 (PCAT86)
    AllOnes:
    mov al, 5
    out Checkpoint, al
    mov al, bl
    sub cx, cx
    out Timer1, al                      ; from $FF
    mov bh, 5
    ;; Also: C14 (PCAT86)
    WaitForZeros:
    jmps *+2
    mov al, $40
    out TimerControl, al
    jmps *+2
    jmps *+2
    in al, Timer1
    and bl, al
    jz TestDma
    loop WaitForZeros
    dec bh
    jnz WaitForZeros
    hlt
.endproc

;; Tests the first DMA controller: writes $FFFF, 0, $5555 and $AAAA to the addresses and counts of its four channels,
;; and reads them back.
;; Also: C15 (PCAT86)
.proc TestDma
    mov ax, BIOS_DATA
    mov ds, ax
    mov al, 6
    out Checkpoint, al
    mov [RestartFlag], dx               ; what it was before the timer's test
    ; Reset it, which also makes the next byte the low one.
    out DmaReset, al
    mov al, $FF
    NextPattern:
    mov bl, al
    mov bh, al
    mov cx, 8
    mov dx, DmaAddress0
    NextRegister:
    out dx, al                          ; the low byte, and then the high one
    jmps *+2
    out dx, al
    mov al, 1                           ; anything but the pattern, should the read give nothing
    jmps *+2
    in al, dx
    jmps *+2
    mov ah, al
    in al, dx
    cmp bx, ax
    je RegisterGood
    hlt
    RegisterGood:
    inc dx
    loop NextRegister
    inc al                              ; $FF was the pattern, and 0 is next
    jz NextPattern
    cmp bl, $55
    jz LastPattern
    cmp bl, $AA
    jz TestSecondDma
    mov al, $55
    jmps NextPattern
    LastPattern:
    mov al, $AA
    jmps NextPattern
.endproc

;; Tests the second DMA controller, as <TestDma> does the first. Its registers are two ports apart.
;; Also: C20 (PCAT86)
.proc TestSecondDma
    mov al, 7
    out Checkpoint, al
    out SecondDmaReset, al
    mov al, $FF
    NextPattern:
    mov bl, al
    mov bh, al
    mov cx, 8
    mov dx, DmaAddress4
    NextRegister:
    out dx, al
    jmps *+2
    out dx, al
    mov al, 1
    jmps *+2
    in al, dx
    jmps *+2
    mov ah, al
    in al, dx
    cmp bx, ax
    je RegisterGood
    hlt
    RegisterGood:
    add dx, 2
    loop NextRegister
    inc al
    jz NextPattern
    cmp bl, $55
    jz LastPattern
    cmp bl, $AA
    jz StartRefresh
    mov al, $55
    jmps NextPattern
    LastPattern:
    mov al, $AA
    jmps NextPattern
.endproc

;; Starts the refresh of the memory and the DMA controllers.
.proc StartRefresh
    mov bx, [RestartFlag]
    mov [Equipment], ax                 ; gives the memory a write, whose value doesn't matter
    mov al, 18                          ; 18/1,193,182 of a second between refreshes: 15 microseconds
    out Timer1, al
    sub al, al                          ; both controllers on
    out DmaCommand, al
    out SecondDmaCommand, al
    mov al, $40                         ; channel 0 and the ones after it: single bytes, verify
    out DmaMode, al
    mov al, $C0                         ; channel 4 takes the first controller's requests
    out SecondDmaMode, al
    jmps *+2
    mov al, $41                         ; channels 1 and 5, then the rest
    out DmaMode, al
    out SecondDmaMode, al
    jmps *+2
    mov al, $42
    out DmaMode, al
    out SecondDmaMode, al
    jmps *+2
    mov al, $43
    out DmaMode, al
    out SecondDmaMode, al
    mov [RestartFlag], bx
    ; Falls into <TestPageRegisters>.
.endproc

;; Tests the page registers, from <DmaPage2> to the one before <RefreshPage>, with 255 rounds of values, each 1 higher
;; than the last round's, and then <RefreshPage> with $CC, $33 and 0.
.proc TestPageRegisters
    mov al, 8
    out Checkpoint, al
    sub al, al
    mov dx, DmaPage2
    mov cx, $00FF                       ; rounds

    ; A different value for each register.
    WriteNext:
    out dx, al
    inc dx
    inc al
    cmp dx, $008F
    jnz WriteNext
    xchg ah, al
    dec ah                              ; what the last one has
    dec dx
    ReadNext:
    sub al, al
    in al, dx
    cmp al, ah
    jnz Halt
    dec ah
    dec dx
    cmp dx, Checkpoint                  ; the first of them is behind
    jnz ReadNext

    ; The next round starts at <Checkpoint>, so that each register after it gets a value that is 1 higher.
    inc ah
    mov al, ah
    loop WriteNext
    mov al, $CC
    NextPattern:
    mov dx, RefreshPage
    mov ah, al
    out dx, al
    sub al, al
    in al, dx
    cmp al, ah
    jnz Halt
    cmp ah, $CC
    jnz WasLast
    mov al, $33
    jmps NextPattern
    WasLast:
    cmp ah, 0
    jz TestRefresh
    sub al, al
    jmps NextPattern
    ;; Also: C26 (PCAT86)
    Halt:
    hlt
.endproc

;; Sees that the memory's refresh comes: its bit in <BoardControl> has to become 1, and then 0.
;; Also: C27 (PCAT86)
.proc TestRefresh
    mov al, 9
    out Checkpoint, al
    sub cx, cx
    WaitForOn:
    in al, BoardControl
    test al, REFRESH_TOGGLE
    loope WaitForOn
    jz TestPageRegisters::Halt
    sub cx, cx                          ; 65,536 refreshes at most
    WaitForOff:
    in al, BoardControl
    test al, REFRESH_TOGGLE
    loopne WaitForOff
    jnz TestPageRegisters::Halt
    ; Falls into <TestKeyboardController>.
.endproc

;; Has the keyboard's controller test itself, reads its inputs, and gives it its command byte. There is still no stack,
;; so SP is set to a word in the ROM that has the address to return to, before each jump to <SendToController> or
;; <WaitForController>.
.proc TestKeyboardController
    mov al, $0A
    out Checkpoint, al
    sub cx, cx
    ;; Also: TST1 (PCAT86)
    Empty:
    in al, KeyboardController
    mov ah, al                          ; read what it still has to give
    test ah, OUTPUT_FULL
    jz NoByte
    in al, KeyboardData
    ;; Also: TST2 (PCAT86)
    NoByte:
    test ah, INPUT_FULL                 ; until it takes a command
    loopne Empty
    jz SelfTest
    ;; Also: ERR0 (PCAT86)
    Halt:
    hlt
    ;; Also: TST4 (PCAT86)
    SelfTest:
    mov al, $0B
    out Checkpoint, al
    mov al, $AA
    mov sp, TestSentReturn-ROM_BASE
    jmps SendToController
    nop
    ;; Also: TST4_B (PCAT86)
    TestSent:
    test al, OUTPUT_FULL                ; a byte from before the test
    jz WaitForResult
    in al, KeyboardData
    ;; Also: TST4_A (PCAT86)
    WaitForResult:
    mov sp, HaveResultReturn-ROM_BASE
    jmps WaitForController
    nop
    ;; Also: TST4_C (PCAT86)
    HaveResult:
    in al, KeyboardData
    cmp al, $55
    mov al, $0C
    out Checkpoint, al
    jnz Halt
    mov al, READ_INPUTS
    mov sp, InputsAskedReturn-ROM_BASE
    jmps SendToController
    nop
    InputsAsked:
    mov sp, HaveInputsReturn-ROM_BASE
    jmps WaitForController
    nop
    HaveInputs:
    in al, KeyboardData
    out DmaPage3, al                    ; kept in a page register until there is memory
    mov al, $60
    mov sp, CommandSentReturn-ROM_BASE
    jmps SendToController
    nop
    ;; Also: TST4_D (PCAT86)
    CommandSent:
    jz WriteCommandByte                 ; it took the command
    mov al, $0D
    out Checkpoint, al
    hlt
    ;; Also: TST4_D1 (PCAT86)
    WriteCommandByte:
    mov al, $5D                         ; interrupts, tested, lock off, keyboard off, older scan codes
    out KeyboardData, al
    jmps TestLowMemory
    nop
.endproc

;; Sends a command to the keyboard's controller, and waits until it has taken it.
;; In: AL = the command
;; Out: zero = set when it was taken, CX = 0 if it wasn't, interrupt = clear
;; Also: C8042 (PCAT86)
.proc SendToController
    cli
    out KeyboardController, al
    sub cx, cx
    WaitUntilTaken:
    in al, KeyboardController
    test al, INPUT_FULL
    loopne WaitUntilTaken
    ret
.endproc

;; Waits for a byte from the keyboard's controller.
;; Out: zero = clear when there is one, AL = <KeyboardController>, BL and CX = changed
;; Also: OBF_42 (PCAT86)
.proc WaitForController
    sub cx, cx
    mov bl, 6                           ; times 65,536 reads
    Wait:
    in al, KeyboardController
    test al, OUTPUT_FULL
    jnz Done
    loop Wait
    dec bl
    jnz Wait
    Done:
    ret
.endproc

;; Tests the first 64K of memory. After a warm start it only clears them.
;; Also: E30A (PCAT86)
.proc TestLowMemory
    mov al, $0E
    out Checkpoint, al
    mov ax, BIOS_DATA
    mov ds, ax
    mov bx, [RestartFlag]
    cld
    mov cx, $2000*4                     ; words
    sub di, di
    sub si, si
    sub ax, ax
    mov ds, ax
    mov es, ax
    cmp bx, $1234
    jnz Test
    jmp ClearLowMemory
    Test:
    mov al, $0F
    out Checkpoint, al
    mov al, BOARD_PARITY_ERROR
    out DmaPage0, al                    ; the board's parity errors count
    mov sp, LowMemoryReturn-ROM_BASE
    jmp TestMemoryBlock
    Tested:
    mov bx, ax                          ; the bits that were wrong
    jnz ShowLowMemoryError
    jmp TestSpeed
.endproc

;; Shows that the first 64K of memory are bad, though there is no memory for a stack or for the display's services:
;; `000000 xxxx 201`, where the four digits are the bits that were wrong. Writes it for both of IBM's first displays. An
;; adapter with a ROM of its own gets nothing.
;; In: BX = the bits that were wrong
;; Also: C31 (PCAT86)
.proc ShowLowMemoryError
    mov al, bh                          ; kept in two page registers
    out DmaPage2, al
    mov al, bl
    out DmaPage3, al
    mov cx, $C000
    ;; Also: M1 (PCAT86)
    LookForRom:
    mov ds, cx
    sub bx, bx
    mov ax, [bx]
    jmps *+2
    cmp ax, $AA55
    jz Looked
    add cx, $0080
    cmp cx, $C800
    jl LookForRom
    and cx, cx                          ; not zero: there is none
    Looked:
    jnz NoRom
    jmp SignalLowMemoryError

    ; The displays off while their 6845s are set up.
    NoRom:
    mov dx, ColorMode
    sub al, al
    out dx, al
    mov dx, MonochromeMode
    mov al, 1
    out dx, al
    sub dx, 4
    mov bx, $F0D4                       ; mode 7's registers in <ModeTables>
    ;; Also: Z_2 (PCAT86)
    SetCrtc:
    mov cx, $0010                       ; 16 of them
    xor ah, ah
    ;; Also: M10 (PCAT86)
    NextRegister:
    mov al, ah
    out dx, al
    inc dx
    inc ah
    cs
    mov al, [bx]
    out dx, al
    inc bx
    dec dx
    loop NextRegister
    mov ah, dl                          ; which of the two it was
    and ah, $F0
    cmp ah, $D0
    jz ClearDisplays
    mov bx, ModeTables-ROM_BASE         ; then mode 0's
    mov dx, COLOR_CRTC
    jmps SetCrtc

    ; Both displays full of spaces, and on again.
    ;; Also: Z_3 (PCAT86)
    ClearDisplays:
    xor di, di
    mov ax, $B000
    mov es, ax
    mov cx, 2048
    mov ax, ' '+7*256
    rep
    stosw
    xor di, di
    mov bx, $B800
    mov es, bx
    mov cx, 8192
    rep
    stosw
    mov dx, MonochromeMode
    mov al, $29                         ; 80 characters a line, on, and blinking
    out dx, al
    inc dx
    mov al, $30
    out dx, al
    mov dx, ColorMode
    mov al, $28                         ; 40 characters a line, on, and blinking
    out dx, al
    inc dx
    mov al, $30
    out dx, al

    ; The address that is bad, six zeros, on one display and then on the other. The second time ends with DS and ES at
    ; both.
    mov ax, cs
    mov ss, ax
    mov bx, $B000
    mov ds, bx
    ;; Also: Z_0 (PCAT86)
    NextDisplay:
    mov al, '0'
    mov cx, 6
    sub di, di
    ;; Also: Z (PCAT86)
    NextZero:
    mov [di], al
    inc di
    inc di
    loop NextZero
    cmp bh, $B8
    jz ShowBits
    sub di, di
    mov bh, $B0
    mov es, bx
    mov bh, $B8
    mov ds, bx
    jmps NextDisplay
    ;; Also: Z_1 (PCAT86)
    ShowBits:
    mov al, ' '
    mov [di], al
    es
    mov [di], al
    inc di
    inc di

    ; The four digits of the bits, for which SP is again at a word with the address to return to.
    in al, DmaPage2
    mov cl, 4
    shr al, cl
    mov sp, ShowDigit2Return-ROM_BASE
    jmps ShowErrorDigit
    nop
    ;; Also: Z1 (PCAT86)
    ShowDigit2:
    in al, DmaPage2
    and al, $0F
    mov sp, ShowDigit3Return-ROM_BASE
    jmps ShowErrorDigit
    nop
    ;; Also: Z2 (PCAT86)
    ShowDigit3:
    in al, DmaPage3
    mov cl, 4
    shr al, cl
    mov sp, ShowDigit4Return-ROM_BASE
    jmps ShowErrorDigit
    nop
    ;; Also: Z3 (PCAT86)
    ShowDigit4:
    in al, DmaPage3
    and al, $0F
    mov sp, ShowErrorReturn-ROM_BASE
    ; Falls into <ShowErrorDigit>.
.endproc

;; Shows a hexadecimal digit on both displays.
;; In: AL = the digit, 0 to 15, DS and ES = the displays' memory, DI = the place
;; Out: DI = the next place
;; Also: PR (PCAT86)
.proc ShowErrorDigit
    add al, $90                         ; $90 to $99, or $9A and up, where DAA then carries
    daa
    adc al, $40
    daa                                 ; $30 and up, or with the carry $41 and up
    mov [di], al
    es
    mov [di], al
    inc di
    inc di
    ret
.endproc

;; Shows ` 201` on both displays, the end of <ShowLowMemoryError>.
;; In: DS and ES = the displays' memory, DI = the place
;; Also: Z4 (PCAT86)
.proc ShowLowMemoryNumber
    mov al, ' '
    mov [di], al
    es
    mov [di], al
    inc di
    inc di
    mov al, '2'
    mov [di], al
    es
    mov [di], al
    inc di
    inc di
    mov al, '0'
    mov [di], al
    es
    mov [di], al
    inc di
    inc di
    mov al, '1'
    mov [di], al
    es
    mov [di], al
    ; Falls into <SignalLowMemoryError>.
.endproc

;; Writes and reads the first word of memory for ever, for a technician's instruments. <Checkpoint> has $DD, then the
;; high byte of the wrong bits, and then the low one.
;; Also: C31_0 (PCAT86)
.proc SignalLowMemoryError
    mov al, $DD
    out Checkpoint, al
    out DmaPage1, al
    sub cx, cx
    ;; Also: C31_A (PCAT86)
    Signal1:
    sub ax, ax
    mov ds, ax
    mov ax, $AA55
    sub di, di
    mov [di], ax
    mov ax, [di]
    loop Signal1
    ;; Also: C31_B (PCAT86)
    Signal2:
    mov [di], ax
    mov ax, [di]
    loop Signal2
    ;; Also: C31_C (PCAT86)
    Signal3:
    mov [di], ax
    mov ax, [di]
    loop Signal3
    ;; Also: C31_D (PCAT86)
    Signal4:
    mov [di], ax
    mov ax, [di]
    loop Signal4
    ;; Also: C31_E (PCAT86)
    Signal5:
    mov [di], ax
    mov ax, [di]
    loop Signal5
    in al, DmaPage2
    out Checkpoint, al
    ;; Also: C31_G (PCAT86)
    Bits1:
    mov ax, $AA55
    mov [di], ax
    mov ax, [di]
    loop Bits1
    ;; Also: C31_H (PCAT86)
    Bits2:
    mov [di], ax
    mov ax, [di]
    loop Bits2
    ;; Also: C31_I (PCAT86)
    Bits3:
    mov [di], ax
    mov ax, [di]
    loop Bits3
    in al, DmaPage3
    out Checkpoint, al
    mov ax, $AA55
    ;; Also: C31_K (PCAT86)
    LowBits1:
    sub di, di
    mov [di], ax
    mov ax, [di]
    loop LowBits1
    ;; Also: C31_L (PCAT86)
    LowBits2:
    mov [di], ax
    mov ax, [di]
    loop LowBits2
    ;; Also: C31_M (PCAT86)
    LowBits3:
    mov [di], ax
    mov ax, [di]
    loop LowBits3
    ;; Also: C31_N (PCAT86)
    LowBits4:
    mov [di], ax
    mov ax, [di]
    loop LowBits4
    jmps SignalLowMemoryError
.endproc

;; Where <ShowErrorDigit> returns to in <ShowLowMemoryError>: this and the three words below.
;; Also: Z1_0 (PCAT86)
ShowDigit2Return:
    .word ShowLowMemoryError::ShowDigit2-ROM_BASE

;; After the second digit.
;; Also: Z2_0 (PCAT86)
ShowDigit3Return:
    .word ShowLowMemoryError::ShowDigit3-ROM_BASE

;; After the third.
;; Also: Z3_0 (PCAT86)
ShowDigit4Return:
    .word ShowLowMemoryError::ShowDigit4-ROM_BASE

;; After the fourth.
;; Also: Z4_0 (PCAT86)
ShowErrorReturn:
    .word ShowLowMemoryNumber-ROM_BASE

;; Clears the first 64K after a warm start, whose mark it keeps.
;; In: CX = $8000 words, AX = 0, ES:DI = 0, BX = the mark
;; Also: CLR_STG (PCAT86)
.proc ClearLowMemory
    rep
    stosw
    mov ax, BIOS_DATA
    mov ds, ax
    mov [RestartFlag], bx
    ; Falls into <TestSpeed>.
.endproc

;; Sets up a stack, and counts loops against the memory's refresh, which the timer makes and not the 80286, to see that
;; the machine runs at the speed it was made for. It halts after a long beep and a short one when it is faster or
;; slower.
;; Also: C33 (PCAT86)
.proc TestSpeed
    mov ax, BIOS_DATA
    mov ds, ax
    mov sp, TEST_STACK
    mov ss, sp
    mov sp, TEST_STACK_TOP
    mov al, $11
    out Checkpoint, al

    ; What <TestKeyboardController> read of the switches and jumpers.
    in al, DmaPage3
    and al, $F0
    mov [BoardJumpers], al
    sub al, al
    out DmaPage3, al
    ; Falls into <TestProtectedRegisters>.
.endproc

;; Tests that the 80286 isn't in protected mode, and that the registers for its tables of descriptors and of interrupts
;; keep what is written. Tests the two flags for the direction and the interrupts too.
.proc TestProtectedRegisters
    smsw ax
    test ax, $000F
    jnz HaltProtected                   ; its four bits have to be 0
    mov al, $12
    out Checkpoint, al
    push ds                             ; also in the segment of the BIOS's variables
    pop es
    mov di, TestIdt
    mov cx, 3
    mov ax, $AAAA
    call CheckTablePointers
    mov ax, $5555
    call CheckTablePointers
    sub ax, ax
    call CheckTablePointers
    sub bp, bp                          ; no errors yet
    std
    pushf
    pop ax
    test ax, $0200                      ; interrupts have to be off
    jnz HaltProtected
    test ax, $0400                      ; and the direction downward
    jz HaltProtected
    cld
    pushf
    pop ax
    test ax, $0400
    jnz HaltProtected
    jmps StartInterrupts
    nop
.endproc

;; A fault of the 80286 that has no message.
;; Also: ERR_PROT (PCAT86)
.proc HaltProtected
    hlt
    jmps HaltProtected
.endproc

;; Writes a pattern to the two registers, reads both back, and halts if they differ.
;; In: AX = the pattern, ES = the segment of <TestIdt>, DS = the same
;; Keeps: AX
;; Also: WRT_PAT (PCAT86)
.proc CheckTablePointers
    mov cx, 3
    rep
    stosw
    mov bp, TestIdt
    es
    lidt [bp+0]
    mov bp, TestIdt
    es
    lgdt [bp+0]                         ; the same three words
    mov bp, TestGdt
    es
    sidt [bp+0]
    mov bp, TestGdt+5                   ; after the five bytes that count of the first
    es
    sgdt [bp+0]
    mov di, TestIdt
    mov ax, [di]
    mov cx, 5                           ; words: five bytes of each
    mov si, TestGdt
    NextWord:
    es
    cmp ax, [si]
    jnz HaltProtected
    inc si
    inc si
    loop NextWord
    ret
.endproc

;; Sets up both interrupt controllers, with all their interrupts held off, points 120 vectors at <UnexpectedInterrupt>,
;; and those from $10 to $1F at the services.
;; Also: C37A (PCAT86)
.proc StartInterrupts
    sub al, al
    out MathReset, al

    ; The first: edge triggered, with another behind it; vectors from $08; the other is at input 2; 8086 mode.
    mov al, $11
    out InterruptControl, al
    jmps *+2
    mov al, 8
    out InterruptMask, al
    jmps *+2
    mov al, 4
    out InterruptMask, al
    jmps *+2
    mov al, 1
    out InterruptMask, al
    jmps *+2
    mov al, $FF
    out InterruptMask, al
    mov al, $13
    out Checkpoint, al

    ; The second, with vectors from $70.
    mov al, $11
    out SecondInterruptControl, al
    jmps *+2
    mov al, FIRST_SECOND_INTERRUPT
    out SecondInterruptMask, al
    mov al, 2                           ; its own number at the first
    jmps *+2
    out SecondInterruptMask, al
    jmps *+2
    mov al, 1
    out SecondInterruptMask, al
    jmps *+2
    mov al, $FF
    out SecondInterruptMask, al
    mov al, $14
    out Checkpoint, al
    mov cx, $0078
    sub di, di
    mov es, di
    NextVector:
    mov ax, UnexpectedInterrupt-ROM_BASE
    stosw
    mov ax, cs
    stosw
    loop NextVector
    mov al, $15
    out Checkpoint, al
    mov di, DisplayVector
    push cs
    pop ds
    mov ax, ds
    mov si, VectorTable-ROM_BASE+16     ; interrupt $10's word
    mov cx, 16
    NextService:
    movsw
    inc di                              ; the segment is the ROM's already
    inc di
    loop NextService
    ; Falls into <CheckSettings>.
.endproc

;; Checks the clock's battery and the sum of the machine's settings, and keeps what is wrong in <CmosDiagnostics>.
.proc CheckSettings
    call SetDataSegment
    mov al, $16
    out Checkpoint, al
    mov al, ClockStatusD+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $80
    jz BatteryDead
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, CMOS_POWER_LOST            ; it was dead before, and the settings with it
    jz BatteryGood
    jmp StartClock
    ;; Also: CMOS1A (PCAT86)
    BatteryDead:
    mov al, $17
    out Checkpoint, al
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg al, ah
    or ah, CMOS_POWER_LOST
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    out CmosData, al
    jmps StartClock
    nop

    ; When the clock was never set up, have it count its crystal of 32,768 Hz.
    ;; Also: CMOS1 (PCAT86)
    BatteryGood:
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    jmps *+2
    xchg al, ah
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    cmp word [RestartFlag], $1234
    jnz Clear
    xchg ah, al
    and al, CMOS_WRONG_MEMORY           ; a warm start doesn't compare the memory's size anew
    jmps Write
    nop
    ;; Also: CMOS1_A (PCAT86)
    Clear:
    sub al, al
    ;; Also: CMOS1_B (PCAT86)
    Write:
    out CmosData, al

    ; The sum of the settings, up to its own place.
    sub bx, bx
    sub cx, cx
    mov cl, CmosDiskettes+NMI_OFF
    mov ch, $AE
    ;; Also: CMOS2 (PCAT86)
    NextByte:
    mov al, cl
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    sub ah, ah                          ; adds a byte to the sum
    adc bx, ax
    inc cl
    cmp ch, cl
    jnz NextByte
    or bx, bx
    jz BadSum                           ; all 0 is no sum either

    ; The sum that the settings have.
    mov al, $AE
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    mov ah, al
    mov al, $AF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp ax, bx
    jz StartClock
    ;; Also: CMOS3 (PCAT86)
    BadSum:
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg al, ah
    or ah, CMOS_BAD_SUM
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    xchg al, ah
    out CmosData, al
    ;; Also: CMOS4 (PCAT86)
    StartClock:
    ; Falls into <SizeMemory>.
.endproc

;; Finds out how much memory there is, in blocks of 64K, and clears it. For the memory above the first megabyte this
;; takes the protected mode, so the 80286 is reset at the end, and goes on at <ChooseDisplay>.
.proc SizeMemory
    mov al, $18
    out Checkpoint, al
    in al, BoardControl
    or al, PARITY_CHECKS_OFF
    jmps *+2
    out BoardControl, al
    mov al, $19
    out Checkpoint, al
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    jmps *+2
    mov al, 1                           ; after the reset, go on at <ChooseDisplay>
    out CmosData, al
    mov sp, TEST_STACK
    mov ss, sp
    mov sp, TEST_STACK_TOP
    call EnterTestMode                  ; goes into protected mode
    mov al, $1A
    out Checkpoint, al

    ; A stack at 0, with DS at the table of descriptors.
    mov ax, GDT_SELECTOR
    mov ds, ax
    mov word [SS_SELECTOR+DescriptorBase], 0
    mov byte [SS_SELECTOR+DescriptorBaseHigh], PROTECTED_STACK_HIGH
    mov si, SS_SELECTOR
    mov ss, si
    mov sp, SEGMENT_64K-2
    smsw ax
    test ax, PROTECTED_MODE
    jnz InProtectedMode
    ;; Also: SHUT_8 (PCAT86)
    FailProtected:
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    jmps *+2
    mov al, 8                           ; shutdown 8 comes back to halt the machine
    out CmosData, al
    jmp ResetProcessor
    ;; Also: SHUT8 (PCAT86)
    HaltAfterFailure:
    hlt
    jmps HaltAfterFailure

    ; A segment at $010000, and up from there.
    ;; Also: VIR_OK (PCAT86)
    InProtectedMode:
    mov word [ES_SELECTOR+DescriptorLimit], SEGMENT_64K
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 1
    mov word [ES_SELECTOR+DescriptorBase], 0
    mov al, $1B
    out Checkpoint, al
    mov bx, 16*4                        ; K: the first block has been tested
    ;; Also: NOT_DONE (PCAT86)
    NextBlock:
    mov ax, ES_SELECTOR
    mov es, ax
    call CheckBlock
    jz BlockGood
    jmp SizeAddedMemory
    ;; Also: NOT_FIN (PCAT86)
    BlockGood:
    add bx, 64
    inc byte [ES_SELECTOR+DescriptorBaseHigh]
    cmp byte [ES_SELECTOR+DescriptorBaseHigh], $0A ; $0A0000 belongs to the displays
    jnz NextBlock
    call KeepMemorySize
    jmp SizeAddedMemory
.endproc

;; Finds out whether there are 64K of memory at ES, and clears them. At the first block without any it keeps the size.
;; In: ES = the block, BX = the kilobytes below it, DS = <GDT_SELECTOR>
;; Out: zero = set when there is, DS = <DATA_SELECTOR> if not
;; Keeps: BX
;; Also: HOW_BIG (PCAT86)
.proc CheckBlock
    sub di, di
    mov ax, $AA55
    mov cx, ax
    es
    mov [di], ax
    mov al, $0F                         ; something else for the bus to hold
    es
    mov ax, [di]
    es
    mov [di], ax
    xor ax, cx
    jnz KeepMemorySize

    ; On a warm start the memory isn't tested later, so see here that its parity can be good, with one bit and then
    ; with all in each byte.
    push ds
    mov ax, DATA_SELECTOR
    mov ds, ax
    cmp word [RestartFlag], $1234
    pop ds
    jnz Clear
    es
    mov word [di], $0101
    in al, BoardControl                 ; forget old parity errors
    jmps *+2
    or al, PARITY_CHECKS_OFF
    out BoardControl, al
    jmps *+2
    and al, PARITY_CHECKS_ON
    out BoardControl, al
    mov ax, $FFFF                       ; changes what is on the bus
    push ax
    pop ax
    es
    mov ax, [di]
    in al, BoardControl
    and al, PARITY_ERRORS
    es
    mov word [di], 0                    ; clears no parity error, but the word is good again
    jnz KeepMemorySize

    ; Clear it, which also gives all its bytes a good parity, and read it back.
    ;; Also: HOW_BIG_2 (PCAT86)
    Clear:
    sub ax, ax
    mov cx, $2000*4
    rep
    stosw
    ret
.endproc

;; Keeps the size of the memory from address 0, and whether it is more than 512K.
;; In: BX = the kilobytes
;; Out: DS = <DATA_SELECTOR>
;; Keeps: BX, FLAGS
;; Also: HOW_BIG_END (PCAT86)
.proc KeepMemorySize
    pushf
    mov al, $1C
    out Checkpoint, al

    ; Say that there are more than 512K.
    mov al, CmosMemoryInfo+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    or al, CMOS_640K
    xchg al, ah
    mov al, CmosMemoryInfo+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    cmp bx, 512
    ja Write
    and al, <(~CMOS_640K)
    Write:
    out CmosData, al
    mov ax, DATA_SELECTOR
    mov ds, ax
    mov [MemorySize], bx
    popf
    ret
.endproc

;; Goes on from $100000 to $FDFFFF.
;; Also: DONE (PCAT86)
.proc SizeAddedMemory
    mov ax, GDT_SELECTOR
    mov ds, ax
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $10
    mov word [ES_SELECTOR+DescriptorBase], 0
    mov al, $1D
    out Checkpoint, al
    sub bx, bx
    ;; Also: NOT_DONE1 (PCAT86)
    NextBlock:
    mov ax, ES_SELECTOR
    mov es, ax
    call CheckAddedBlock
    jz BlockGood
    jmps TestAddressLines
    nop
    ;; Also: DONEA (PCAT86)
    BlockGood:
    add bx, 64
    inc byte [ES_SELECTOR+DescriptorBaseHigh]
    ;; Also: NOT_END_BASE (PCAT84)
    NextOne:
    cmp byte [ES_SELECTOR+DescriptorBaseHigh], $FE
    jnz NextBlock                       ; the ROMs show again at $FE0000
    call KeepAddedMemorySize
    jmps TestAddressLines
    nop
.endproc

;; Finds out whether there are 64K of memory at ES, as <CheckBlock> does.
;; In: ES = the block, BX = the kilobytes below it, from the first megabyte, DS = <GDT_SELECTOR>
;; Out: zero = set when there is
;; Keeps: BX
;; Also: HOW_BIG1 (PCAT86)
.proc CheckAddedBlock
    sub di, di
    mov ax, $AA55
    mov cx, ax
    es
    mov [di], ax
    mov al, $0F
    es
    mov ax, [di]
    es
    mov [di], ax
    xor ax, cx
    jnz KeepAddedMemorySize
    push ds
    mov ax, DATA_SELECTOR
    mov ds, ax
    cmp word [RestartFlag], $1234
    pop ds
    jnz Clear
    es
    mov word [di], $0101
    mov ax, $FFFF                       ; changes what is on the bus
    push ax
    pop ax
    es
    mov ax, [di]
    in al, BoardControl
    test al, ADAPTER_PARITY_ERROR
    es                                  ; clears no parity error, but the word is good again
    mov word [di], 0
    jnz KeepAddedMemorySize
    ;; Also: HOW_BIG_2A (PCAT86)
    Clear:
    sub ax, ax
    mov cx, $2000*4
    rep
    stosw
    ret
.endproc

;; Keeps the size of the memory above the first megabyte.
;; In: BX = the kilobytes
;; Keeps: BX
;; Also: HOW_BIG_END1 (PCAT86)
.proc KeepAddedMemorySize
    mov al, $1E
    out Checkpoint, al

    ; Keep the kilobytes that were found above the first megabyte.
    mov al, CmosFoundMemory+NMI_OFF
    out CmosAddress, al
    jmps *+2
    mov al, bl
    out CmosData, al
    jmps *+2
    mov al, CmosFoundMemoryHigh+NMI_OFF
    out CmosAddress, al
    jmps *+2
    mov al, bh
    out CmosData, al
    ret
.endproc

;; Tests that address lines 19 to 23 work: a word of 0 at each of their addresses has to leave the $FFFF at address 0.
;; Also: DONE1 (PCAT86)
.proc TestAddressLines
    mov al, $1F
    out Checkpoint, al
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 0
    mov dx, $FFFF                       ; at address 0, first $FFFF
    call CheckAddressLine
    sub dx, dx
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 8
    call CheckAddressLine
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $10
    call CheckAddressLine
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $20
    call CheckAddressLine
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $40
    call CheckAddressLine
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $80
    call CheckAddressLine
    jmps CheckAddressLine::Done
    nop
.endproc

;; Writes a word at a segment, and reads address 0.
;; In: <ES_SELECTOR>'s descriptor = the segment, DX = the word, DI = 0, DS = <GDT_SELECTOR>
;; Also: SD0 (PCAT86)
.proc CheckAddressLine
    sub di, di
    mov ax, ES_SELECTOR
    mov es, ax
    es
    mov [di], dx
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 0

    ; The first vector again, which the test of the address lines overwrote.
    mov ax, ES_SELECTOR
    mov es, ax
    es
    cmp word [di], $FFFF
    jz Good
    jmp SizeMemory::FailProtected
    ;; Also: SD1 (PCAT86)
    Good:
    ret
    ;; Also: SD2 (PCAT86)
    Done:
    mov al, $20
    out Checkpoint, al
    jmp ResetProcessor
.endproc

;; Shutdown 1, after <SizeMemory>. Finds out what display to use: the settings say it, and have to agree with the switch
;; on the board and with the adapters' ROMs. If they don't, it is the switch that counts.
;; Also: SHUT1 (PCAT86)
.proc ChooseDisplay
    mov al, $21
    out Checkpoint, al
    mov sp, STARTUP_STACK
    mov ss, sp
    mov sp, STARTUP_STACK_TOP
    mov ax, BIOS_DATA
    mov ds, ax
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $C0                        ; the settings are bad
    jz SettingsGood
    jmps FindDisplayRom::BadSettings
    nop
    ;; Also: M_OK (PCAT86)
    SettingsGood:
    mov ah, al
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    and al, $DF                         ; the display may be right again
    out CmosData, al
    mov al, CmosEquipment+NMI_OFF
    jmps *+2
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    mov ah, al
    test al, $30                        ; a display without a ROM of its own
    jnz FindDisplayRom::HasDisplay
    call FindDisplayRom
    jz FindDisplayRom::Agrees
    ; An adapter with a ROM isn't there either, which only the factory may do.
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jz FindDisplayRom::KeepEquipment
    jmps FindDisplayRom::BadSettings
    nop
.endproc

;; Looks for a ROM of a display adapter, from $C0000 to $C7800.
;; Out: zero = set when there is one, CX = its segment, or $C800
;; Keeps: AX, DX, SI, DI, DS
;; Also: CHK_VIDEO (PCAT86)
.proc FindDisplayRom
    mov cx, $C000
    ;; Also: CHK_VIDEO1 (PCAT86)
    Look:
    push ax
    push ds
    mov ds, cx
    sub bx, bx
    mov ax, [bx]
    pop ds                              ; what every ROM begins with
    cmp ax, $AA55
    pop ax
    jz Done
    add cx, $0080
    cmp cx, $C800
    jl Look
    and cx, cx                          ; not zero: none
    ;; Also: CHK_VIDEO2 (PCAT86)
    Done:
    ret
    ;; Also: MOS_OK_1 (PCAT86)
    HasDisplay:
    call FindDisplayRom
    jz BadSettings                      ; yet there is an adapter with a ROM
    mov al, ah
    test byte [BoardJumpers], MONOCHROME_SWITCH
    jz SwitchForColor                   ; the switch says a color display
    and al, $30
    cmp al, $30
    jnz BadSettings
    mov al, ah
    jmps Agrees
    nop
    ;; Also: MOS_OK_2 (PCAT86)
    SwitchForColor:
    and al, $30
    cmp al, $30
    mov al, ah
    jz BadSettings
    ;; Also: MOS_OK (PCAT86)
    Agrees:
    test al, 1                          ; at least one diskette drive, if not in the factory
    jnz KeepEquipment
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jz KeepEquipment
    ;; Also: BAD_MOS (PCAT86)
    BadSettings:
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $C0
    jnz Guess
    xchg al, ah
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    xchg al, ah
    or al, $20                          ; <CMOS_BAD_SETTINGS>
    out CmosData, al
    ;; Also: BAD_MOS1 (PCAT86)
    Guess:
    call FindDisplayRom                 ; also with a diskette drive
    mov al, 1                           ; the adapter's ROM shall choose
    jz KeepEquipment
    test byte [BoardJumpers], MONOCHROME_SWITCH
    mov al, $11                         ; 40 characters a line
    jz KeepEquipment
    mov al, $31                         ; monochrome
    ;; Also: NORMAL_CONFIG (PCAT86)
    KeepEquipment:
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jnz NoFactory
    and al, $3E                         ; no diskette drive
    ;; Also: NORM1 (PCAT86)
    NoFactory:
    sub ah, ah
    mov [Equipment], ax
    cmp word [RestartFlag], $1234
    jz TestDisplay
    mov al, $60
    call SendToController
    mov al, $4D                         ; interrupts, tested, the lock without effect, and the older scan codes
    out KeyboardData, al
    sub cx, cx
    call SendToController::WaitUntilTaken
    mov cx, $7FFF
    ;; Also: TST6 (PCAT86)
    WaitForByte:
    in al, KeyboardController
    test al, OUTPUT_FULL
    loope WaitForByte
    pushf
    mov al, KEYBOARD_OFF
    call SendToController
    popf
    jz TestDisplay
    in al, KeyboardData
    mov [RestartFlag], al               ; $64 here starts the tests again and again
    cmp al, $65
    jne TestDisplay
    jmp RunFactoryProgram
.endproc

;; Sets up both of IBM's first displays, and tests the one to use: its memory, and that two status bits come and go.
;; Also: E6 (PCAT86)
.proc TestDisplay
    ; Set up both, whether they are there or not: mode 7 on the monochrome adapter, modes 3 and 1 on the color one.
    mov ax, [Equipment]
    push ax
    mov al, $30
    mov [Equipment], ax
    sub ah, ah
    int DISPLAY_INTERRUPT
    mov al, $20
    mov [Equipment], ax
    sub ah, ah
    int DISPLAY_INTERRUPT
    mov ax, 1
    int DISPLAY_INTERRUPT               ; and then mode 1
    pop ax
    mov [Equipment], ax
    and al, $30
    jnz HasNoRom

    ; An adapter with a ROM sets its own vector. Until then interrupt $10 does nothing.
    push ds
    push ax
    sub ax, ax
    mov ds, ax
    mov di, DisplayVector
    mov word [di], $FF53
    pop ax
    pop ds
    jmp StartDisplayRoms
    HasNoRom:
    cmp al, $30
    je SetMode
    inc ah                              ; mode 1
    cmp al, $20
    jne SetMode
    mov ah, 3                           ; mode 3
    SetMode:
    xchg ah, al                         ; AL = the mode, AH = the switches' bits
    push ax
    sub ah, ah
    int DISPLAY_INTERRUPT
    pop ax
    push ax
    mov bx, $B000
    mov dx, MonochromeMode
    mov cx, 2048                        ; the words of the monochrome adapter
    mov al, 1
    cmp ah, $30
    je TestBlock
    mov bh, $B8
    mov dx, ColorMode
    mov ch, $20                         ; and $2000 of the color one
    dec al
    TestBlock:
    out dx, al
    mov es, bx
    mov ds, bx
    ror cx, 1                           ; half of them
    call TestMemoryBlock
    jne ReportDisplayError
    mov al, $22
    out Checkpoint, al

    ; A bar: 40 spaces of black on white at the top.
    pop ax
    push ax
    mov ah, 0
    int DISPLAY_INTERRUPT
    mov ax, $7020
    sub di, di
    mov cx, 40
    rep
    stosw
    pop ax
    push ax
    cmp ah, $30
    mov dx, MonochromeStatus
    je TestStatus
    mov dx, ColorStatus
    TestStatus:
    mov ah, 8                           ; the retrace, and then bit 0
    NextBit:
    sub cx, cx
    WaitForOn:
    in al, dx
    and al, ah
    jnz IsOn
    loop WaitForOn
    jmps ReportDisplayError
    IsOn:
    sub cx, cx
    WaitForOff:
    in al, dx
    and al, ah
    jz IsOff
    loop WaitForOff
    jmps ReportDisplayError
    nop
    IsOff:
    mov cl, 3                           ; from bit 3 to bit 0, and then none
    shr ah, cl
    jnz NextBit
    ShowCursor:
    pop ax                              ; the mode
    mov ah, 0
    int DISPLAY_INTERRUPT
    ; Falls into <StartDisplayRoms>.
.endproc

;; Looks for ROMs on display adapters, from $C0000 to $C7FFF, and lets each set itself up.
;; Also: E18_1 (PCAT86)
.proc StartDisplayRoms
    mov dx, $C000
    NextRom:
    mov al, $23
    out Checkpoint, al
    mov ds, dx
    sub bx, bx
    mov ax, [bx]
    push bx                             ; gives the bus time
    pop bx
    cmp ax, $AA55
    jnz Skip
    call StartRom
    jmps IsLast
    Skip:
    add dx, $0080
    IsLast:
    cmp dx, $C800
    jl NextRom
    mov al, $24
    out Checkpoint, al
    jmp TestInterruptControllers
.endproc

;; The display failed: a long beep and two short ones. Tries the other of IBM's first displays then.
;; Also: E17 (PCAT86)
.proc ReportDisplayError
    call SetDataSegment
    mov byte [FactoryErrors], $0C       ; error 0C hexadecimal
    cmp byte [RestartFlag], $64
    jz TryOther
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jz TryOther
    mov dx, $0102
    call ErrorBeeps
    ;; Also: E19 (PCAT86)
    TryOther:
    push ds
    mov ax, [Equipment]
    and al, $30
    cmp al, $30
    jz TryColor
    mov byte [FactoryErrors], $0D       ; error 0D hexadecimal
    mov dx, MonochromeMode
    mov al, 1
    out dx, al
    mov bx, $B000
    mov ds, bx
    mov ax, $AA55
    sub bx, bx
    mov [bx], ax
    jmps *+2
    mov ax, [bx]
    cmp ax, $AA55
    pop ds
    jnz NoDisplay
    or word [Equipment], $0030
    mov ax, [Equipment]
    sub ah, ah
    int DISPLAY_INTERRUPT
    jmps Found
    nop
    ;; Also: TRY_COLOR (PCAT86)
    TryColor:
    mov al, 1
    sub ah, ah
    int DISPLAY_INTERRUPT
    mov dx, ColorMode
    mov al, 0
    out dx, al
    mov bx, $B800
    mov ds, bx
    mov ax, $AA55
    sub bx, bx
    mov [bx], ax
    jmps *+2
    mov ax, [bx]
    cmp ax, $AA55
    pop ds
    jnz NoDisplay
    and word [Equipment], $FFCF
    or word [Equipment], $0010
    mov al, 1
    sub ah, ah
    int DISPLAY_INTERRUPT
    Found:
    pop ax                              ; the mode that <TestDisplay> left
    mov ax, [Equipment]
    and al, $30
    cmp al, $30
    sub al, al                          ; for the monochrome display 0, which is mode 7
    jz SetIt
    inc al                              ; 40 characters a line
    SetIt:
    push ax
    jmp TestDisplay::ShowCursor

    ; Interrupt $10 does nothing. A word stays on the stack.
    NoDisplay:
    push ds
    sub ax, ax
    mov ds, ax
    mov di, DisplayVector
    mov word [di], $FF53
    pop ds
    jmp StartDisplayRoms
.endproc
