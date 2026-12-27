; retrocore: style=strict

;; The start of the machine: the tests of the processor, the board, the memory and the devices.

;; IBM's part number and copyright.
Copyright:
    .byte "1504036 COPR. IBM 1981,1983"

;; Where the first tests go when their subroutines return. There is no stack in RAM yet, so SP points here, and each
;; `RET` takes the next word.
;; Also: Z1 (PCJR83)
TestReturns:
    .word TestRoms::FirstHalfDone-ROM_BASE
    .word TestRoms::SecondHalfDone-ROM_BASE
    .word TestRoms::First2KDone-ROM_BASE
    .word TestRoms::ScreenDone-ROM_BASE
    .word TestRoms::WindowDone-ROM_BASE

;; What follows the memory's size on the screen.
;; Also: F3B (PCJR83)
KilobytesText:
    .byte " KB"

;; Where <Beep> returns to in <ShowError>, a word for each beep: two that go on there, and a third, for errors $05xx in
;; the service's modes, that stops, as there may be no memory for a stack.
;; Also: EX_0 (PCJR83)
PowerOnErrorExits:
    .word ShowError::WaitAfterBeep-ROM_BASE
    .word ShowError::WaitAfterBeep-ROM_BASE
    .word Stop-ROM_BASE

;; Where <SetUpFactoryPort> returns to in <SendError>, as there may be no memory for a stack.
;; Also: EX1 (PCJR83)
FactoryErrorExit:
    .word SendErrorBytes-ROM_BASE

;; What the screen shows before an error's letter.
;; Also: ERROR_ERR (PCJR83)
ErrorText:
    .byte "ERROR"

;; What the screen shows after <ErrorText> for the memory. The letters of the other parts follow.
;; Also: MEM_ERR (PCJR83)
MemoryErrorLetter:
    .byte 'A'

;; The keyboard's letter.
;; Also: KEY_ERR (PCJR83)
KeyboardErrorLetter:
    .byte 'B'

;; The cassette's letter.
;; Also: CASS_ERR (PCJR83)
CassetteErrorLetter:
    .byte 'C'

;; The serial port's letter.
;; Also: COM1_ERR (PCJR83)
SerialPortErrorLetter:
    .byte 'D'

;; The modem's letter.
;; Also: COM2_ERR (PCJR83)
ModemErrorLetter:
    .byte 'E'

;; The ROM's letter.
;; Also: ROM_ERR (PCJR83)
RomErrorLetter:
    .byte 'F'

;; A cartridge's letter.
;; Also: CART_ERR (PCJR83)
CartridgeErrorLetter:
    .byte 'G'

;; The diskette's letter.
;; Also: DISK_ERR (PCJR83)
DisketteErrorLetter:
    .byte 'H'

;; The ports that a printer may be at.
;; Also: F4 (PCJR83)
PrinterPortTable:
    .word $0378
    .word $0278

;; What the interrupt controller's mask is ANDed with to let the interrupt of a serial port through: 4 for the modem's,
;; then 3 for the other's. It is also the end of <PrinterPortTable>.
;; Also: F4E (PCJR83), IMASKS (PCJR83)
PrinterPortTableEnd:
    .byte $EF
    .byte $F7

;; Starts the machine: the interrupts, the sound and the video off, and then the tests. A test writes its number to
;; <FactoryPort> before it begins, for the factory's equipment.
;; Also: RESET (PCJR83), START (PCJR83)
.proc Reset
    mov al, 0
    out NmiMask, al
    dec al

    ; The factory's equipment sees $FF, and each later test's number one less.
    out FactoryPort, al
    in al, NmiMask                      ; reading it forgets a key that has come
    cli

    ; The sound chip's attenuators to silence, with $9F and $BF, and then $FF twice. That is $DF's place, for the third
    ; voice, but AL keeps the bits of the value before it.
    mov ax, $108F
    mov dx, $00C0
    mov cx, 4
    NextVoice:
    or al, ah
    out dx, al
    add ah, $20
    loop NextVoice
    mov al, WATCHDOG_ON+DISKETTE_NO_RESET ; no motor, and the controller not held in reset
    out DisketteControl, al

    ; Reading the port makes the gate array take the next byte as the number of a register. Bit 0 of its reset register
    ; stops it at once.
    mov dx, DisplayControl
    in al, dx
    mov al, 4
    out dx, al
    mov al, 1
    out dx, al
    ; Falls into <TestProcessor>.
.endproc

;; Test 1: the 8088's flags, conditional jumps and registers. After an error, $0001 goes to the factory's ports and the
;; machine stops.
.proc TestProcessor
    mov ah, $D5
    sahf
    jnc ProcessorError
    jnz ProcessorError
    jnp ProcessorError
    jns ProcessorError
    lahf
    mov cl, 5
    shr ah, cl
    jnc ProcessorError
    mov al, $40
    shl al, 1
    jno ProcessorError
    xor ah, ah
    sahf
    jbe ProcessorError
    js ProcessorError
    jp ProcessorError
    lahf
    mov cl, 5
    shr ah, cl
    jc ProcessorError
    shl ah, 1
    jo ProcessorError
    mov ax, $FFFF
    stc
    NextPattern:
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
    jnc HaveZeros
    xor ax, di
    jnz ProcessorError
    clc
    jmps NextPattern
    HaveZeros:
    or ax, di
    jz TestBoardPorts
    ProcessorError:
    mov dx, $0010                       ; 0 to ports $10 and $11, and then 1 to $11
    mov al, 0
    out dx, al
    inc dx
    out dx, al
    inc al
    out dx, al
    hlt
.endproc

;; Test 2: the 8255's ports A and B hold any byte. The error is $0002.
.proc TestBoardPorts
    mov al, $FE
    out FactoryPort, al
    mov al, OUTPUT_AND_STATUS           ; ports A and B out, C in
    out BoardModes, al
    sub ax, ax
    NextByte:
    mov al, ah
    out KeyboardData, al
    in al, KeyboardData
    out BoardControl, al
    in al, BoardControl
    cmp al, ah
    jne PortError
    inc ah
    jnz NextByte
    jmps SetPages
    PortError:
    mov bl, 2
    jmp ShowError
    SetPages:
    xor al, al
    out KeyboardData, al
    in al, BoardStatus
    and al, %00001000                   ; bit 3 is 0 with the memory expansion
    mov al, $1B                         ; the CPU's and the display's 16K are the last of 64K
    jnz HavePages
    mov al, $3F                         ; or of 128K
    HavePages:
    mov dx, PageRegister
    out dx, al
    mov al, %00001101                   ; the cassette's motor and the speaker off
    out BoardControl, al

    ; The 6845's registers, for 40 columns.
    mov al, $FD
    out FactoryPort, al
    mov dx, COLOR_CRTC
    mov bx, ModeTables-ROM_BASE
    mov cx, $0010
    nop
    xor ah, ah
    NextCrtcRegister:
    mov al, ah
    out dx, al
    inc dx
    inc ah
    cs
    mov al, [bx]
    out dx, al
    inc bx
    dec dx
    loop NextCrtcRegister

    ; The gate array's first five registers get 0, which leaves the picture off.
    mov dx, DisplayControl
    in al, dx
    mov cx, 5                           ; register 4, its reset, is one of them
    xor ah, ah
    NextArrayRegister:
    mov al, ah
    out dx, al
    xor al, al
    out dx, al
    inc ah
    loop NextArrayRegister
    ; Falls into <TestRoms>.
.endproc

;; Tests 4 and 5: the sums of the ROM's two halves, of 32K, and the memory. <RomSum> and <TestMemory> return here
;; through <TestReturns>, as there is no memory to trust yet. The errors are $0003 and $0004 for the ROM's halves.
.proc TestRoms
    mov al, $FC
    out FactoryPort, al
    xor si, si
    mov ax, cs
    mov ss, ax
    mov ds, ax
    mov cx, $8000
    mov sp, TestReturns-ROM_BASE
    jmp RomSum
    FirstHalfDone:
    jz TestSecondHalf
    mov bx, 3
    jmp ShowError
    TestSecondHalf:
    mov cx, $8000
    jmp RomSum
    SecondHalfDone:
    jz TestFirst2K
    mov bx, 4
    jmp ShowError

    ; The first 2K, with the vectors and the BIOS's variables.
    TestFirst2K:
    mov al, $FB
    out FactoryPort, al
    mov cx, $0400
    xor ax, ax
    mov es, ax
    jmp TestMemory
    First2KDone:
    jnz MemoryError
    mov al, $FA
    out FactoryPort, al

    ; The last 2K of 128K, with the display's part. It was to be the last of 64K without an expansion, but
    ; <KeyboardData> has the 0 of <SetPages> here, never $1B.
    mov cx, $0400
    in al, KeyboardData
    cmp al, $1B
    mov ax, $0F80
    je HaveScreen
    mov ah, $1F
    HaveScreen:
    mov es, ax
    jmp TestMemory
    ScreenDone:
    jz TestWindow

    ; The error is $04xx, with 1 for each wrong bit. With the expansion the even bytes are the board's memory and the
    ; odd ones the expansion's: $04xx is then for the even ones, $05xx for the odd ones and $06xx for both.
    MemoryError:
    mov bh, 4
    in al, BoardStatus
    and al, %00001000
    jz WithExpansion
    mov bl, cl
    or bl, ch
    jmps ShowIt
    WithExpansion:
    cmp ah, 2
    mov bl, cl
    je ShowIt
    inc bh
    or bl, ch
    cmp ah, 1
    je ShowIt
    inc bh
    ShowIt:
    jmp ShowError

    ; The same 2K, through the window on the display's memory at $B8000. The error is $0005.
    TestWindow:
    mov al, $F9
    out FactoryPort, al
    mov cx, $0400
    mov ax, $BB80
    mov es, ax
    jmp TestMemory
    WindowDone:
    jz SetUpVectors
    mov bx, 5
    jmp ShowError
.endproc

;; Sets up the stack, the interrupts' vectors and the first of the BIOS's variables. A vector without a service goes to
;; <UnexpectedInterrupt>.
.proc SetUpVectors
    mov ax, $0030
    mov ss, ax
    mov sp, STARTUP_STACK_TOP
    xor ax, ax
    mov ds, ax
    mov word [BIOS_DATA*16+DisplayPage], 7 ; the last of the eight pages of 2K
    mov bx, 64
    in al, BoardStatus
    and al, 8
    mov al, $1B
    jnz HaveSize
    add bx, 64
    mov al, $3F
    HaveSize:
    mov [BIOS_DATA*16+AllMemory], bx    ; in kilobytes
    mov [BIOS_DATA*16+PageRegisterValue], al
    mov ax, TEST_DATA
    mov ds, ax

    ; From here on <NextTest> counts the tests down, and tells the factory's ports.
    mov byte [TestNumber], $F8
    call NextTest

    ; Programs from a diskette call the factory's error routine through this.
    mov word [FactoryReturn], SendError-ROM_BASE
    mov ax, cs
    mov [FactoryReturn+2], ax
    mov ax, 0
    mov ds, ax
    mov cx, 255
    sub di, di
    mov es, di
    NextVector:
    mov ax, UnexpectedInterrupt-ROM_BASE
    stosw
    mov ax, cs
    stosw
    loop NextVector
    mov word [OtherKeysVector], OtherDeviceKeys-ROM_BASE

    ; Interrupts $10 to $1F: their offsets alone are in the ROM.
    mov di, DisplayVector
    push cs
    pop ds
    mov si, VectorTable-ROM_BASE+16
    mov cx, 16
    NextService:
    movsw
    inc di
    inc di
    loop NextService

    ; Interrupts $80 to $8F, for the tests in the ROM and on IBM's diskettes.
    mov di, $0200
    mov si, $4000
    mov cx, 16
    NextTestVector:
    movsw
    inc di
    inc di
    loop NextTestVector
    mov ds, cx
    mov word [TestVectors+4], FindPlace-ROM_BASE
    mov word [TestVectors+8], ShowText-ROM_BASE
    mov word [TestVectors+$24], TestJoysticks-ROM_BASE
    mov bx, $1118                       ; a joystick port, 40 columns, no DMA, 48K
    in al, BoardStatus
    and al, 8
    jnz HaveEquipment
    or bl, 4                            ; 64K on the board
    HaveEquipment:
    mov [BIOS_DATA*16+Equipment], bx
    ; Falls into <TestInterruptController>.
.endproc

;; Tests the interrupt controller: its mask holds 0 and $FF, and no interrupt comes while all are masked. The error is
;; $07xx, where xx tells the interrupts that came.
.proc TestInterruptController
    call NextTest
    mov al, $13                         ; edges, and one controller
    out InterruptControl, al
    mov al, 8                           ; its interrupts are 8 to 15
    out InterruptMask, al
    mov al, 9                           ; the 8088, with buffers
    out InterruptMask, al
    mov al, 0
    mov bl, al
    out InterruptMask, al
    in al, InterruptMask
    or al, al
    jnz ControllerError
    mov al, $FF
    out InterruptMask, al
    in al, InterruptMask
    add al, 1                           ; $FF becomes 0
    jnz ControllerError
    sti
    mov cx, $0050
    ;; Also: HOT1 (PCJR83)
    WaitForInterrupt:
    loop WaitForInterrupt
    mov bl, [BIOS_DATA*16+LastInterrupt]
    or bl, bl
    jz TestTimers
    ;; Also: GERROR (PCJR83)
    ControllerError:
    mov bh, 7
    jmp ShowError
.endproc

;; Tests the timer's three counters: that each bit goes on and off, that counter 0's output can clock counter 1, that
;; counter 0 interrupts, and that counter 2's output changes. The errors are $0800 to $0806.
;; Also: END_TESTG (PCJR83)
.proc TestTimers
    mov al, WATCHDOG_ON+WATCHDOG_STROBE+DISKETTE_NO_RESET ; starts the diskette adapter's watchdog
    out DisketteControl, al
    mov al, WATCHDOG_ON+DISKETTE_NO_RESET
    out DisketteControl, al
    call NextTest
    mov ax, $0176
    mov bx, $FFFF
    call SetTimer
    mov ax, $0036
    call SetTimer
    mov al, %00100000                   ; counter 0's output clocks counter 1
    out NmiMask, al
    mov ah, 0
    call CheckCounterBits
    jnb CheckTimer1
    mov bl, 0
    jmp ShowTimerError
    ;; Also: TIMER1_NZ (PCJR83)
    CheckTimer1:
    in al, Timer1
    mov ah, al
    in al, Timer1
    cmp ax, $FFFF                       ; has it counted at all?
    jne WaitForTick
    mov bl, 1
    jmp ShowTimerError
    ;; Also: TIMER0_INTR (PCJR83)
    WaitForTick:
    sti
    in al, InterruptMask
    and al, $FE                         ; counter 0's interrupt alone
    and [BIOS_DATA*16+LastInterrupt], al
    out InterruptMask, al
    mov cx, $FFFF
    ;; Also: WAIT_INTR_LOOP (PCJR83)
    NextLook:
    test byte [BIOS_DATA*16+LastInterrupt], 1
    jne HaveTick
    loop NextLook
    mov bl, 2
    jmps ShowTimerError
    ;; Also: RESET_INTRS (PCJR83)
    HaveTick:
    cli

    ; The game port's upper four bits, which are the joysticks' buttons, are a mode when the factory's plug is in: the
    ; factory then gets a sign of life with each tick.
    mov dx, GamePort
    in al, dx
    and al, $F0
    cmp al, $10
    je TickForFactory
    or al, al
    jnz CheckTimer1Bits
    TickForFactory:
    mov word [TimerVector], FactoryTick-ROM_BASE
    mov word [TickVector], FactoryTick-ROM_BASE
    mov al, $FE
    out InterruptMask, al
    sti
    ;; Also: TIME_1 (PCJR83)
    CheckTimer1Bits:
    mov al, 0                           ; the 1.19 MHz clock again, and no NMI
    out NmiMask, al
    mov ah, 1
    call CheckCounterBits
    jnb CheckTimer2
    mov bl, 3
    jmps ShowTimerError
    ;; Also: TIMER2_INIT (PCJR83)
    CheckTimer2:
    mov ax, $02B6
    mov bx, $FFFF
    call SetTimer
    in al, BoardControl
    or al, %00000001
    out BoardControl, al
    mov ah, 2
    call CheckCounterBits
    jnb CheckOutput
    mov bl, 5
    jmps ShowTimerError
    ;; Also: REINIT_T2 (PCJR83)
    CheckOutput:
    in al, BoardControl
    and al, %11111110
    out BoardControl, al
    mov ax, $02B0                       ; its output goes high at the end of the count
    mov bx, $000A
    call SetTimer
    in al, BoardStatus                  ; it must be low meanwhile
    and al, %00100000
    jz StartTimer2
    mov bl, 4
    jmps ShowTimerError
    StartTimer2:
    in al, BoardControl
    or al, %00000001
    out BoardControl, al
    mov cx, $000A
    WaitForEnd:
    loop WaitForEnd
    in al, BoardStatus
    and al, %00100000
    jnz TestDisplay
    mov bl, 6
    ;; Also: TIMER_ERROR (PCJR83)
    ShowTimerError:
    mov bh, 8
    call ShowError
    jmps TestDisplay
.endproc

;; What holds the counts of timers 0, 1 and 2, in <TimerControl>.
;; Also: LATCHES (PCJR83)
LatchCommands:
    .byte $00
    .byte $40
    .byte $80

;; Reads a counter until each of its 16 bits has been 1, and then until each has been 0.
;; In: AH = the counter, 0 to 2
;; Out: carry = set if a bit stays the same
;; Also: BITS_ON_OFF (PCJR83)
.proc CheckCounterBits
    xor bx, bx
    xor si, si
    mov dx, Timer0
    add dl, ah
    mov di, LatchCommands-ROM_BASE
    xor al, al
    xchg al, ah
    add di, ax
    ;; Also: OUTER_LOOP (PCJR83)
    NextPass:
    mov cx, 8
    ;; Also: INNER_LOOP (PCJR83)
    NextRound:
    push cx
    mov cx, $FFFF
    ;; Also: TST_BITS (PCJR83)
    NextRead:
    cs
    mov al, [di]
    out TimerControl, al
    push ax                             ; gives the timer time
    pop ax
    in al, dx
    or si, si
    jne Zeros
    or al, 1                            ; an even count is all that mode 3 gives
    or bl, al
    in al, dx
    or bh, al
    cmp bx, $FFFF
    jmps Check
    ;; Also: SECOND (PCJR83)
    Zeros:
    and bl, al
    in al, dx
    and bh, al
    or bx, bx
    ;; Also: TST_CMP (PCJR83)
    Check:
    je PassDone
    loop NextRead
    pop cx
    loop NextRound
    stc
    ret
    ;; Also: CHK_END (PCJR83)
    PassDone:
    pop cx
    inc si
    cmp si, 2
    jne NextPass
    clc
    ret
.endproc

;; Tests the display's circuits: the vertical retrace, how many lines it shows, the time between two retraces, its
;; interrupt, and each of the four dots of a color. The error is $09xx.
;; Also: POD13_END (PCJR83)
.proc TestDisplay
    call NextTest
    cli

    ; Counter 1 is to measure the time between two retraces: it starts with the second byte of its count.
    mov al, %01110000
    out TimerControl, al
    mov cx, $8000
    WaitForTimer:
    loop WaitForTimer
    mov al, 0
    out Timer1, al
    sub ax, ax
    int $10
    mov ax, $0507
    int $10
    mov dx, DisplayControl
    sub cx, cx
    WaitForRetrace:
    in al, dx
    test al, %00001000
    jne InRetrace
    loop WaitForRetrace
    mov bl, 0
    jmps ToError
    InRetrace:
    xor al, al
    out Timer1, al
    sub bx, bx
    xor cx, cx
    WaitForItsEnd:
    in al, dx
    test al, %00001000
    jz LineDone
    loop WaitForItsEnd
    mov bl, 1
    jmps ToError
    LineDone:
    sub cx, cx
    WaitForLine:
    in al, dx
    test al, %00000001
    jne InLine
    test al, %00001000
    jne FrameDone
    loop WaitForLine
    mov bl, 2
    jmps ToError
    InLine:
    test al, %00001000
    jz LineShown
    mov bl, 3
    jmps ToError
    LineShown:
    sub cx, cx
    WaitForLineEnd:
    in al, dx
    test al, %00000001
    jz CountLine
    loop WaitForLineEnd
    mov bl, 4
    jmps ToError
    CountLine:
    inc bx
    jz FrameDone
    test al, %00001000
    jz LineDone
    FrameDone:
    mov al, $40
    out TimerControl, al
    cmp bx, $00C8                       ; the lines from one retrace to the next
    je CheckTime
    mov bl, 5
    ToError:
    jmps DisplayError
    CheckTime:
    in al, Timer1
    mov ah, al
    nop
    in al, Timer1
    xchg ah, al
    sti
    nop
    cmp ax, $A0AC
    jge CheckShortTime
    mov bl, 6
    jmps DisplayError
    CheckShortTime:
    cmp ax, $C460                       ; it counts down, so the higher count is the shorter time
    jle CheckInterrupt
    mov bl, 7
    jmps DisplayError
    CheckInterrupt:
    sub cx, cx
    in al, InterruptMask
    and al, %11011111
    out InterruptMask, al
    and [BIOS_DATA*16+LastInterrupt], al
    sti
    NextLook:
    test byte [BIOS_DATA*16+LastInterrupt], %00100000
    jnz CheckDots
    loop NextLook
    mov bl, 8
    jmps DisplayError
    CheckDots:
    in al, InterruptMask
    or al, %00100000
    out InterruptMask, al

    ; A row of bright white blocks, for the dots.
    mov ax, $09DB
    mov bx, $077F
    mov cx, 40

    ; AH picks the dot that bit 4 of the status shows: 0 blue, 1 green, 2 red and 3 intensity.
    int $10
    xor ax, ax
    NextDot:
    sub cx, cx
    out dx, al
    WaitForDot:
    in al, dx
    test al, %00010000
    jnz HaveDot
    loop WaitForDot

    ; $091x: the dot doesn't go on. $092x: it doesn't go off.
    mov bl, $10
    or bl, ah
    jmps DisplayError
    HaveDot:
    sub cx, cx
    WaitForNoDot:
    in al, dx
    test al, %00010000
    je DotDone
    loop WaitForNoDot
    mov bl, $20
    or bl, ah
    jmps DisplayError
    DotDone:
    inc ah
    cmp ah, 4
    je Passed
    mov al, ah
    jmps NextDot
    DisplayError:
    mov bh, 9
    jmp ShowError
    Passed:
    call SetDataSegment
    mov ax, 1
    int $10
    mov ax, $0507
    int $10
    cmp word [RestartFlag], $1234
    je NoLogo
    call ShowLogo
    NoLogo:
    ; Falls into <SetUpKeyboard>.
.endproc

;; Sets up the keyboard. A key's bits come by the interrupt that
;; can't be masked. Until the tests are over, <SaveScanCode> only keeps the scan code.
.proc SetUpKeyboard
    ; Counter 1 divides by 65,536, a square wave.
    mov al, %01110110
    out TimerControl, al
    mov al, 0
    out Timer1, al
    nop
    nop
    out Timer1, al
    call NextTest
    xor ax, ax
    mov ds, ax
    mov word [NmiVector], KeyboardBits-ROM_BASE
    mov word [KeyboardMapVector], SaveScanCode-ROM_BASE
    push cs
    pop ax
    mov [KeyboardMapVector+2], ax
    call SetDataSegment
    mov si, KeyBuffer
    mov [KeyBufferHead], si
    mov [KeyBufferTail], si
    mov [KeyBufferStart], si
    add si, 32
    mov [KeyBufferEnd], si
    in al, NmiMask                      ; forgets a key that has come
    mov al, $80
    out NmiMask, al
    ; Falls into <TestAllMemory>.
.endproc

;; Finds the size of the memory, up to 640K, and tests it, or after a warm start clears it. The screen counts the
;; kilobytes. The error is $0Axx to $0Cxx for the first 128K, as $04xx to $06xx before, and $1yxx for the segment $y000
;; above it, up to $7000. The comparison has a sign, so segments $8000 and $9000 give $0Axx to $0Cxx too.
.proc TestAllMemory
    call NextTest
    mov bx, 64
    in al, BoardStatus
    test al, %00001000
    jne HaveBoard
    add bx, 64
    HaveBoard:
    push bx                             ; without the display's 16K
    sub bx, 16
    mov [MemorySize], bx
    pop bx
    mov dx, $2000
    sub di, di
    mov cx, $AA55
    NextSegment:
    mov es, dx
    es
    mov [di], cx
    mov al, $0F                         ; so that the bus holds another value
    es
    mov ax, [di]
    xor ax, cx
    jnz HaveSize
    add dx, $1000
    add bx, 64
    cmp dh, $A0
    jne NextSegment
    HaveSize:
    mov [AllMemory], bx
    mov ax, 4                           ; 4K are good so far: the first 2K, and those of the display
    call ShowMemorySize

    ; From 2K to 62K, which is 60K.
    mov dx, $0080
    mov cx, $7800
    NextPart:
    mov es, dx
    push cx
    push bx
    push ax
    call TestMemory
    jz PartDone
    jmp MemoryFailed
    PartDone:
    pop ax
    pop bx
    pop cx
    cmp ch, $78
    pushf
    add ax, 60
    popf
    je ShowCount
    add ax, 2
    ShowCount:
    call ShowMemorySize
    cmp ax, bx
    jne CheckSecondPart
    jmp TestKeyboard
    CheckSecondPart:
    cmp ax, 128
    je AddedMemory
    mov dx, $0F80
    mov cx, $0400

    ; The last 2K of the first 64K, and then the second 64K but for its last 2K, which are done.
    mov es, dx
    push ax
    push bx
    push dx
    call TestMemory
    jnz MemoryFailed
    pop dx
    pop bx
    pop ax
    add ax, 2
    mov dx, $1000
    mov cx, $7C00
    jmps NextPart
    AddedMemory:
    mov dx, $2000
    NextAdded:
    cmp bx, ax
    jne TestAdded
    jmp TestKeyboard
    TestAdded:
    mov cx, $4000                       ; 32K at a time
    mov es, dx
    push ax
    push bx
    push dx
    call TestMemory
    jnz MemoryFailed
    pop dx
    pop bx
    pop ax
    add ax, 32
    call ShowMemorySize
    add dh, 8
    jmps NextAdded
.endproc

;; Shows a size on the screen's row 20, unless this is a warm start.
;; In: AX = the kilobytes
;; Also: Q35 (PCJR83)
.proc ShowMemorySize
    call SetDataSegment
    cmp word [RestartFlag], $1234
    je Done
    ; AX goes to three decimal digits on the stack.
    push bx
    push cx
    push dx
    push ax
    mov ah, 2
    mov dx, $1421
    mov bh, 7
    int $10
    pop ax
    push ax
    mov bx, 10
    mov cx, 3
    NextDigit:
    xor dx, dx
    div bx
    or dl, $30
    push dx
    loop NextDigit
    mov cx, 3
    NextShown:
    pop ax
    call PrintCharacter
    loop NextShown
    mov cx, 3
    mov si, KilobytesText-ROM_BASE
    NextLetter:
    cs
    mov al, [si]
    inc si
    call PrintCharacter
    loop NextLetter
    pop ax
    pop dx
    pop cx
    pop bx
    Done:
    ret
.endproc

;; What <TestAllMemory> does about bad memory: it shows the error and stops.
;; In: CX = the bits that are wrong, AH = 2 for the even bytes, 1 for the odd ones and 3 for both. The segment is on the
;; stack, or for most of the first 128K the kilobytes so far.
;; Also: Q39 (PCJR83)
.proc MemoryFailed
    pop dx
    cmp dx, $2000
    jl BelowExpansion
    mov bl, cl
    or bl, ch
    mov cl, 4
    shr dh, cl
    mov bh, $10
    or bh, dh
    jmps ShowIt
    BelowExpansion:
    mov bh, $0A
    in al, BoardStatus
    and al, %00001000
    jz WithExpansion
    mov bl, cl
    or bl, ch
    jmps ShowIt
    WithExpansion:
    cmp ah, 2
    mov bl, cl
    je ShowIt
    inc bh
    or bl, ch
    cmp ah, 1
    je ShowIt
    inc bh
    ShowIt:
    mov si, MemoryErrorLetter-ROM_BASE
    call ShowError
    cli
    hlt
.endproc

;; Tests the keyboard: no key has come by itself, and what the timer sends over the keyboard's cable's input arrives.
;; The errors are $2000 for bits that weren't a key's, $22xx for a stuck key, and $2101 to $2103 for the circuits.
;; Also: Q43 (PCJR83)
.proc TestKeyboard
    call NextTest
    call SetDataSegment
    mov bx, KeyBuffer
    mov al, [bx]
    or al, al
    je CheckStrays
    mov bh, $22
    mov bl, al
    jmps KeyboardError
    CheckStrays:
    cmp byte [KeyboardErrors], 0
    je CheckCircuits
    mov bx, $2000
    KeyboardError:
    mov si, KeyboardErrorLetter-ROM_BASE

    ; A warm start doesn't show it, and neither does a start of the ROM's tests by Ctrl, Alt and Ins.
    cmp word [RestartFlag], $4321
    je ToDone
    cmp word [RestartFlag], $1234
    je ToDone
    call ShowError
    ToDone:
    jmp Done
    CheckCircuits:
    mov dx, GamePort
    in al, dx
    and al, $F0                         ; not in the factory's burn-in
    jz Done
    in al, BoardStatus                  ; with the keyboard's cable in, its own circuit is in the way
    and al, %10000000
    jz Done
    in al, BoardControl
    and al, %11111100
    out BoardControl, al

    ; Counter 2 makes the 37.3 kHz that the infrared receiver looks for.
    mov al, $B6
    out TimerControl, al
    mov al, $40                         ; bit 6 sends it to the keyboard's input
    out NmiMask, al
    mov al, 32
    mov dx, Timer0+2
    out dx, al
    sub ax, ax
    mov cx, ax
    out dx, al
    in al, BoardControl
    or al, 1
    out BoardControl, al
    WaitForBit:
    in al, BoardStatus
    and al, %01000000
    jnz CheckInterrupt
    loop WaitForBit
    mov bl, 2
    jmps CircuitError

    ; A bit has come. The interrupt that it makes is not a key's.
    CheckInterrupt:
    push es
    sub ax, ax
    mov es, ax
    es
    mov word [NmiVector], UnexpectedInterrupt-ROM_BASE
    mov [LastInterrupt], al
    in al, BoardControl
    or al, %00110000
    out BoardControl, al
    mov al, $C0
    out NmiMask, al
    mov cx, $0100
    WaitForInterrupt:
    loop WaitForInterrupt
    in al, BoardControl
    and al, %11001111
    out BoardControl, al
    mov al, [LastInterrupt]
    or al, al
    mov bl, 3
    es
    mov word [NmiVector], KeyboardBits-ROM_BASE
    pop es
    jz CircuitError
    mov al, 0
    out NmiMask, al
    in al, BoardControl
    and al, %11111110
    out BoardControl, al
    WaitForNoBit:
    in al, BoardStatus
    and al, %01000000
    jz Done
    loop WaitForNoBit
    mov bl, 1
    CircuitError:
    mov bh, $21
    jmp KeyboardError
    Done:
    mov al, 0
    out NmiMask, al
    ; Falls into <TestCassette>.
.endproc

;; Tests the cassette's circuits: what counter 2 sends out has to come back with the right time between its edges. For
;; the factory and the service it also tests that the motor's relay moves. The errors are $2300, and $23FF for the
;; relay.
.proc TestCassette
    call NextTest
    in al, BoardControl
    or al, %00001001
    out BoardControl, al
    in al, InterruptMask
    or al, 1
    out InterruptMask, al
    mov al, $B6
    out TimerControl, al
    mov ax, 1234                        ; 1,034 microseconds
    out Timer2, al
    mov al, ah
    out Timer2, al
    sub cx, cx
    loop *
    in al, BoardStatus
    and al, $10
    mov [TapeLevel], al
    call ReadHalfPeriod
    call ReadHalfPeriod
    jcxz CassetteError
    push bx
    call ReadHalfPeriod
    pop ax
    jcxz CassetteError
    add ax, bx                          ; both halves of a wave
    cmp ax, $0A9A
    jnc CassetteError
    cmp ax, $08AD
    jc CassetteError

    ; The upper four bits of the game port are 1 in the factory's tests, and 4 in the service's.
    mov dx, GamePort
    in al, dx
    and al, $F0
    cmp al, %00010000
    je CheckRelay
    cmp al, %01000000
    jne TestSerialPorts
    CheckRelay:
    in al, BoardControl
    mov dl, al
    and al, %11100101                   ; bits 1, 3 and 4 off: the motor on
    out BoardControl, al
    xor cx, cx
    WaitForRelay:
    loop WaitForRelay
    call ReadHalfPeriod
    call ReadHalfPeriod
    mov al, dl
    out BoardControl, al
    jcxz TestSerialPorts                ; with the relay in, no edges come
    mov bx, $23FF
    jmps ShowIt
    CassetteError:
    mov bx, $2300
    ShowIt:
    mov si, CassetteErrorLetter-ROM_BASE
    call ShowError
    ; Falls into <TestSerialPorts>.
.endproc

;; Tests the serial port, and the modem if there is one. The errors are $23xx and $24xx.
;; Also: T13_END (PCJR83)
.proc TestSerialPorts
    in al, InterruptMask
    and al, $FE
    out InterruptMask, al
    in al, NmiMask
    mov al, $80
    out NmiMask, al
    call NextTest
    mov dx, SERIAL_PORT
    call TestSerialPort
    jnc TestModem
    mov si, SerialPortErrorLetter-ROM_BASE
    call ShowError
    ;; Also: TM (PCJR83)
    TestModem:
    call NextTest
    in al, BoardStatus
    and al, %00000010
    jne SetUpServices
    mov dx, MODEM_PORT
    call TestSerialPort
    jnc SetUpServices
    mov si, ModemErrorLetter-ROM_BASE
    call ShowError

    ; Interrupts 8 to 15 get their services.
    SetUpServices:
    sub ax, ax
    mov es, ax
    mov cx, 8
    push cs
    pop ds
    mov si, VectorTable-ROM_BASE
    mov di, TimerVector
    NextVector:
    movsw
    inc di
    inc di
    loop NextVector
    mov ds, cx

    ; The other services.
    mov word [PrintScreenVector], PrintScreen-ROM_BASE
    mov word [KeyboardMapVector], TranslateKey-ROM_BASE
    mov word [LowFontVector], Font-ROM_BASE
    mov word [BasicVector], StartBasic-ROM_BASE
    push cs
    pop ax
    mov [BasicVector+2], ax
    ; Falls into <StartCartridges>.
.endproc

;; Looks for ROMs from $C0000 to $EFFFF, every 2K: a cartridge's or an adapter's starts with $AA55. Each is checked and
;; started by <StartRom>. The error is $25xx.
.proc StartCartridges
    mov al, 1
    out FactoryTickPort, al
    call NextTest
    mov dx, $C000
    ;; Also: ROM_SCAN_1 (PCJR83)
    NextRom:
    mov ds, dx
    sub bx, bx
    mov ax, [bx]
    push bx
    pop bx
    cmp ax, $AA55
    jnz Skip
    call StartRom
    jmps IsLast
    ;; Also: NEXT_ROM (PCJR83)
    Skip:
    add dx, $0080
    ;; Also: ARE_WE_DONE (PCJR83)
    IsLast:
    cmp dx, $F000
    jl NextRom
    call NextTest
    call SetDataSegment
    mov al, $FF
    mov [DriveTracks], al               ; no drive's head has a known track
    mov [DriveTracks+1], al
    mov [DriveTracks+2], al
    in al, BoardStatus
    and al, %00000100
    jz HaveDrive
    jmp FinishStart
    HaveDrive:
    or byte [Equipment], 1
    cmp word [RestartFlag], 0
    jne CheckController
    mov al, %00001010                   ; read what has interrupted
    out InterruptControl, al
    in al, InterruptControl
    and al, %01000000
    jnz CheckController
    mov bl, 3                           ; $2603
    jmps DisketteError
    CheckController:
    mov al, DISKETTE_NO_RESET
    out DisketteControl, al
    mov ah, 0
    mov dl, ah
    int $13
    test ah, $FF
    mov bl, 1                           ; $2601
    jnz DisketteError
    mov al, DRIVE_ENABLE+DISKETTE_NO_RESET
    out DisketteControl, al
    sub cx, cx
    WaitForMotor:
    loop WaitForMotor
    WaitMore:
    loop WaitMore
    xor dx, dx
    mov ch, 1
    mov [DrivesAtHome], dl
    call MoveToTrack
    mov bl, 2                           ; $2602
    jc DisketteError
    mov ch, 34
    call MoveToTrack
    jnc CountDrives
    mov bl, 2
    DisketteError:
    mov bh, $26
    mov si, DisketteErrorLetter-ROM_BASE
    call ShowError

    ; An adapter with a register at $E2 answers with the drive's number, 1 or 2. Its bits 4 and 5 then tell how many
    ; drives there are. IBM made none for sale.
    CountDrives:
    mov al, DISKETTE_NO_RESET+$2
    out DisketteControl, al
    in al, $E2
    and al, %00000110
    cmp al, %00000010
    jne MotorOff
    mov al, DISKETTE_NO_RESET+$4
    out DisketteControl, al
    in al, $E2
    and al, %00000110
    cmp al, %00000100
    jne MotorOff
    in al, $E2
    and al, %00110000
    jz MotorOff
    cmp al, %00010000
    mov ah, %01000000
    je SetCount
    mov ah, %10000000
    SetCount:
    or [Equipment], ah
    MotorOff:
    mov al, DISKETTE_NO_RESET
    out DisketteControl, al
    ; Falls into <FinishStart>.
.endproc

;; Sets up the last of the variables, beeps once, or twice after an error, and waits for Enter then. It finds the
;; printers and the serial ports.
;; Also: F15 (PCJR83)
.proc FinishStart
    mov byte [LastInterrupt], 0
    mov di, PrinterTimeouts
    push ds
    pop es
    mov ax, $1414                       ; 20 for the printers
    stosw
    stosw
    mov ax, $0101                       ; and 1 for the serial ports
    stosw
    stosw
    in al, InterruptMask
    and al, $FE
    out InterruptMask, al
    push ds
    mov ax, TEST_DATA
    mov ds, ax
    cmp byte [AnyErrors], 0
    pop ds
    je NoError
    mov dl, 2
    call ErrorBeeps
    ;; Also: ERR_WAIT (PCJR83)
    WaitForEnter:
    mov ah, 0
    int $16
    cmp ah, $1C                         ; Enter's scan code
    jne WaitForEnter
    jmps FindPrinters
    NoError:
    mov dl, 1
    call ErrorBeeps
    FindPrinters:
    mov bp, PrinterPortTable-ROM_BASE
    xor si, si
    NextPrinter:
    cs
    mov dx, [bp+0]
    mov al, $AA                         ; what a printer's port keeps
    out dx, al
    push ds
    in al, dx
    pop ds
    cmp al, $AA
    jne NoPrinter
    mov [si+PrinterPorts], dx
    inc si
    inc si
    NoPrinter:
    inc bp
    inc bp
    cmp bp, 65
    jne NextPrinter
    ; Falls into <FindSerialPorts>.
.endproc

;; Finds the modem and gives it and the serial port their numbers, finds a printer on the serial port, and starts from a
;; diskette, a cartridge or Cassette BASIC. With 0 in the high four bits of <GamePort>, which has the tests go round in
;; the factory, or 2, the service's mode, it starts the tests again instead, and with 1, or with <RestartFlag> $4321, it
;; goes to the tests in the ROM.
.proc FindSerialPorts
    xor bx, bx
    mov dx, $03FA
    ; The modem's 8250 answers with bits 3 to 7 zero. The modem is COM1 when it is there.
    in al, dx
    test al, $F8
    jnz AddSerialPort
    mov word [bx+SerialPorts], $03F8
    inc bx
    inc bx
    AddSerialPort:
    mov word [bx+SerialPorts], $02F8
    inc bx
    inc bx
    mov ax, si

    ; The printers go to bits 14 and 15 of <Equipment>, and the serial ports to 9 to 11.
    mov cl, 3
    ror al, cl
    or al, bl
    or [Equipment+1], al
    mov cx, ax

    ; IBM's Compact Printer: its cable takes the port's request to send back to its carrier detect. The wrap plug of
    ; the tests takes it to clear to send too.
    mov bx, $02FE
    mov dx, $02FC
    sub al, al
    out dx, al
    jmps *+2
    xchg dx, bx
    in al, dx
    jmps *+2
    mov al, 2
    xchg dx, bx
    out dx, al
    jmps *+2
    xchg dx, bx
    in al, dx
    test al, %00001000
    jz HavePrinter
    test al, %00000001
    jnz HavePrinter
    sub al, al
    xchg dx, bx
    out dx, al
    jmps *+2
    xchg dx, bx
    in al, dx
    and al, %00001000
    jz HavePrinter
    or cl, %00100000                    ; bit 13 of <Equipment>: a printer on the serial port
    test cl, %11000000                  ; it is a printer only without another
    jnz HavePrinter
    or cl, %01000000
    mov word [PrinterPorts], $02F8
    HavePrinter:
    or [Equipment+1], cl
    xor dx, dx
    test cl, $40                        ; one printer?
    jz Start
    cmp word [SerialPorts], $02F8
    je SetUpPrinter
    inc dx
    SetUpPrinter:
    mov ax, $0087                       ; 1,200 bits a second, no parity, two stop bits and 8 bits
    int $14
    test ah, $1E                        ; any error in the line's status?
    jnz Start
    mov ax, $0118                       ; Cancel empties the printer
    int $14
    Start:
    mov dx, GamePort
    in al, dx
    and al, $F0
    jnz CheckMode
    TestAgain:
    jmp Reset

    ; In the service's mode the tests go round.
    CheckMode:
    cmp al, %00100000
    je TestAgain
    cmp word [RestartFlag], $4321
    je StartTests
    cmp al, %00010000
    je StartTests

    ; A cartridge that goes in or out resets the machine, and then it needs no memory test.
    mov word [RestartFlag], $1234
    int $19
    StartTests:
    cli
    sub ax, ax
    mov ds, ax
    mov word [TimerVector], TimerInterrupt-ROM_BASE
    int $80
    ; Falls into <ShowError>.
.endproc

;; Tells about a test that failed. In the factory's modes the error goes to <SendError>. Before the display is tested it
;; is beeps, two, or three in the service's mode for $05xx. Later the screen shows ERROR and a letter, or in the
;; service's modes the error's number. It stops then, but for an error of $20xx and more outside those modes.
;; In: BX = the error, SI = the offset of its letter in <MemoryErrorLetter>
;; Also: E_MSG (PCJR83)
.proc ShowError
    mov dx, GamePort
    in al, dx
    and al, $F0
    jnz CheckSystemTest
    jmp SendError
    CheckSystemTest:
    cmp al, %00010000
    jne NotFactory
    jmp SendError
    NotFactory:
    mov dh, al
    cmp bh, $0A
    jl CountBeeps
    push bx
    push si
    push dx
    mov ah, 2
    mov dx, $1521
    mov bh, 7
    int $10
    mov si, ErrorText-ROM_BASE
    mov cx, 5
    ;; Also: EM_O (PCJR83)
    NextLetter:
    cs
    mov al, [si]
    inc si
    call PrintCharacter
    loop NextLetter

    ; The first blank on row 22, as there may be letters from before.
    mov dh, $16
    ;; Also: EM_1 (PCJR83)
    FindBlank:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    inc dl
    cmp al, ' '
    jne FindBlank
    pop dx
    pop si
    pop bx
    cmp dh, %00100000
    je ShowNumber
    cmp dh, %01000000
    je ShowNumber
    cs
    mov al, [si]
    call PrintCharacter
    cmp bh, $20
    jge GoOn
    jmp Stop
    ;; Also: EM_2 (PCJR83)
    GoOn:
    push ds
    push ax
    mov ax, TEST_DATA
    mov ds, ax
    mov [AnyErrors], bh
    pop ax
    pop ds
    ret
    ;; Also: SERV_OUT (PCJR83)
    ShowNumber:
    mov al, bh
    push bx
    call PrintByte
    pop bx
    mov al, bl
    call PrintByte
    jmp Stop

    ; The stack may not work. <Beep> returns to where <PowerOnErrorExits> says: twice to the wait below, and then to
    ; the machine's stop.
    ;; Also: BEEPS (PCJR83)
    CountBeeps:
    cli
    mov ax, cs
    mov ss, ax
    mov dl, 2
    mov sp, PowerOnErrorExits-ROM_BASE
    ;; Also: EB (PCJR83)
    NextBeep:
    mov bl, 1                           ; a short one
    jmp Beep
    WaitAfterBeep:
    loop WaitAfterBeep
    dec dl
    jnz NextBeep
    cmp bh, 5
    jne Stop
    cmp dh, %00100000
    je BeepAgain
    cmp dh, %01000000
    jne Stop
    BeepAgain:
    mov bl, 1
    jmp Beep
.endproc

;; Sends an error to the factory's equipment, by ports $11 and $12, and then by the serial port, after <TestNumber>.
;; Then it stops.
;; In: BX = the error
;; Also: MFG_OUT (PCJR83)
.proc SendError
    cli
    in al, BoardControl
    and al, $FC                         ; the speaker off
    out BoardControl, al
    mov dx, FactoryErrorHigh
    mov al, bh
    out dx, al
    inc dx                              ; <FactoryErrorLow>
    mov al, bl
    out dx, al
    mov ax, TEST_DATA
    mov ds, ax
    mov ax, cs
    mov ss, ax
    mov sp, FactoryErrorExit-ROM_BASE   ; there may be no stack in RAM
    mov dx, $02FB
    jmp SetUpFactoryPort
.endproc

;; The rest of <SendError>, which <SetUpFactoryPort> returns to.
;; In: DX = the serial port's data port
;; Also: M01 (PCJR83)
.proc SendErrorBytes
    mov cx, dx
    mov dx, $02FC
    sub al, al
    out dx, al
    mov dx, $02FE
    WaitUntilClear:
    in al, dx                           ; clear to send
    and al, %00010000
    jz WaitUntilClear
    dec dx
    xchg dx, cx
    mov al, [TestNumber]
    out dx, al
    jmps *+2
    xchg dx, cx
    WaitForFirst:
    in al, dx
    and al, %00100000
    jmps *+2
    jz WaitForFirst
    xchg dx, cx
    mov al, bh
    out dx, al
    jmps *+2
    xchg dx, cx
    WaitForSecond:
    in al, dx
    and al, %00100000
    jmps *+2
    jz WaitForSecond
    mov al, bl
    xchg dx, cx
    out dx, al
    ; Falls into <Stop>.
.endproc

;; Stops the machine: no diskette motor, no interrupts.
;; Also: TOTLTPO (PCJR83)
.proc Stop
    cli
    sub al, al
    out DisketteControl, al
    out NmiMask, al
    hlt
    ret
.endproc

;; Checks that the bits of an 8250's registers that are always 0 are 0, and clears its status.
;; In: DX = its first port
;; Out: carry = set if one isn't, BL = 2 for the interrupt enable register, 3 for the interrupt identification, 4 for
;; the modem control and 5 for the line status, DX = its first port when all are
;; Also: I8250 (PCJR83)
.proc CheckSerialZeros
    in al, dx
    mov bl, 2
    call ReadRegisterAfter
    and al, %11110000
    jne Failed
    call ReadNextRegister
    and al, %11111000
    jne Failed
    inc dx
    call ReadNextRegister
    and al, %11100000
    jne Failed
    call ReadNextRegister
    and al, %10000000
    jne Failed
    mov al, $60                         ; as it is when it has nothing to send
    out dx, al
    jmps *+2
    inc dx
    xor al, al
    out dx, al                          ; forgets the changes
    call ReadRegister
    sub dx, 6
    in al, dx
    clc
    ret
    Failed:
    stc
    ret
.endproc

;; Sets a bit in an 8250's status, and waits for the interrupt that it makes.
;; In: AH = the bit, BH = the interrupt's identification: 0 modem status, 2 ready to send, 4 a byte has come, 6 line
;; status, BL = 1 to read the status again, which ends the interrupt, or 0, CX = the status register's distance from the
;; interrupt identification register, DX = the port of the status register
;; Out: AL = $FF if that interrupt didn't come, else the last register read
;; Keeps: AH, BX, CX, SI, DI, DS
;; Also: ICT (PCJR83)
.proc TestSerialInterrupt
    in al, dx
    jmps *+2
    or al, ah
    out dx, al
    sub dx, cx
    push cx
    sub cx, cx
    WaitForInterrupt:
    in al, dx
    test al, 1
    je Check
    loop WaitForInterrupt
    Check:
    pop cx
    cmp al, bh
    jne Failed
    or bl, bl
    je Done
    add dx, cx
    in al, dx
    jmps Done
    Failed:
    mov al, $FF
    Done:
    ret
.endproc

;; Interrupt $19: starts the first sector of a diskette. Without a diskette drive, or after an error, interrupt $18
;; starts a cartridge or Cassette BASIC. Another machine code program may call this too.
;; Also: BOOT_STRAP (PCJR83)
.proc BootServices
    sti
    sub ax, ax                          ; text of 40 columns
    int $10
    sub ax, ax
    mov ds, ax
    in al, BoardStatus
    and al, %00000100
    jnz NoDiskette
    mov word [DisketteTableVector], DisketteTable-ROM_BASE
    mov [DisketteTableVector+2], cs
    mov cx, 4
    Try:
    push cx
    mov ah, 0
    int $13
    jc Check
    mov ax, $0201
    sub dx, dx
    mov es, dx
    mov bx, BootSector
    mov cx, 1
    int $13
    Check:
    pop cx
    jnc StartSector
    loop Try
    NoDiskette:
    int $18
    StartSector:
    jmpf 0:BootSector
.endproc

;; Tests up to 32K words of memory, and leaves it full of zeros. After a warm start it only writes the zeros. Each
;; byte's data lines are tested with all 256 values in the first byte, and then every word with $AAAA, $5555, $00FF,
;; $FF00 and 0, up and down.
;; In: CX = the words, ES = the segment
;; Out: zero = clear if a word was wrong, CX = its wrong bits, AH = 1 for its high byte, 2 for the low one and 3 for
;; both. After an error in the test of the first byte, CH is the value that was written, not wrong bits, and AH is 3, or
;; 2 for the value 0.
;; Keeps: ES
;; Also: PODSTG (PCJR83)
.proc TestMemory
    cld
    sub di, di
    sub ax, ax
    mov ds, ax
    mov bx, [BIOS_DATA*16+RestartFlag]
    cmp bx, $1234
    mov dx, es
    mov ds, dx
    jne CheckTests
    Clear:
    rep
    stosw
    mov ds, ax                          ; clearing the lowest memory loses <RestartFlag>
    mov [BIOS_DATA*16+RestartFlag], bx
    mov ds, dx
    ret
    CheckTests:
    cmp bx, $4321                       ; $4321 starts the tests again, with no memory test
    je Clear
    NextValue:
    mov [di], al
    mov al, [di]
    xor al, ah
    jz ValueKept
    jmp Failed
    ;; Also: PY (PCJR83)
    ValueKept:
    inc ah
    mov al, ah
    jnz NextValue
    mov bp, cx

    ; Up: $AAAA in all.
    mov ax, $AAAA
    mov bx, ax
    mov dx, $5555
    rep
    stosw
    dec di
    dec di

    ; Down: each $AAAA becomes $5555.
    std
    mov si, di
    mov cx, bp
    NextDown:
    lodsw
    xor ax, bx
    jnz Failed
    mov ax, dx
    stosw
    loop NextDown
    mov cx, bp

    ; Up: each $5555 becomes $00FF. Then down, and each $00FF becomes $FF00.
    cld
    inc si
    inc si
    mov di, si
    mov bx, dx
    mov dx, $00FF
    ;; Also: PX (PCJR83)
    NextWord:
    lodsw
    xor ax, bx
    jnz Failed
    mov ax, dx
    stosw
    loop NextWord
    mov cx, bp
    std
    dec si
    dec si
    mov di, si
    mov bx, dx
    not dx
    or dl, dl
    jz NextWord                         ; once more, the other way
    cld
    add si, 4

    ; Up: each $FF00 becomes 0.
    not dx
    mov di, si
    mov cx, bp
    NextLast:
    lodsw
    xor ax, dx
    jnz Failed
    stosw
    loop NextLast
    std
    dec si
    dec si

    ; In the service's and the factory's modes, with a stack in RAM, wait some seconds for the memory to lose what
    ; isn't refreshed.
    mov dx, GamePort
    in al, dx
    and al, $F0
    cmp al, $F0
    je CheckZeros
    mov cx, cs
    mov bx, ss
    cmp cx, bx
    je CheckZeros
    mov al, 24
    WaitForRefresh:
    loop WaitForRefresh
    dec al
    jnz WaitForRefresh
    CheckZeros:
    mov cx, bp
    NextZero:
    lodsw
    or ax, ax
    jnz Failed
    loop NextZero
    jmps Done
    Failed:
    mov cx, ax
    xor ah, ah
    or ch, ch
    jz CheckLow
    inc ah
    CheckLow:
    or cl, cl
    jz HaveBytes
    add ah, 2
    HaveBytes:
    or ah, ah
    Done:
    cld
    ret
.endproc

;; Shows IBM's logo and a bar of the 16 colors below it.
;; Keeps: AX, BX, CX, DX, BP, DS
;; Also: PUT_LOGO (PCJR83)
.proc ShowLogo
    push ds
    push bp
    push ax
    push bx
    push cx
    push dx
    mov bp, LogoText-ROM_BASE
    mov dx, $8000                       ; to the screen, from row 0
    mov bl, %00011111                   ; bright white on blue
    int $82
    mov bl, %00000000
    mov dl, 0
    ;; Also: AGAIN (PCJR83)
    NextColor:
    mov dh, $94                         ; to the screen, from row 20
    mov bp, ColorBar-ROM_BASE
    int $82
    inc bl
    cmp dl, 32
    jl NextColor
    pop dx
    pop cx
    pop bx
    pop ax
    pop bp
    pop ds
    ret
.endproc

;; IBM's logo for <ShowText>: the length and one more, the blank and the block that the counts below give in turn, and
;; then a row's counts of blanks and of blocks, up to -5. -4 ends it.
;; Also: LOGO (PCJR83)
LogoText:
    .byte 3
    .byte ' ', 220
    .byte 40, 251
    .byte 40, 251
    .byte 2, 7, 1, 9, 3, 4, 9, 4, 1, 251
    .byte 2, 7, 1, 10, 2, 5, 7, 5, 1, 251
    .byte 2, 7, 1, 11, 1, 6, 5, 6, 1, 251
    .byte 4, 3, 5, 3, 3, 3, 3, 5, 3, 5, 3, 251
    .byte 4, 3, 5, 3, 3, 3, 3, 6, 1, 6, 3, 251
    .byte 4, 3, 5, 8, 4, 13, 3, 251
    .byte 4, 3, 5, 7, 5, 13, 3, 251
    .byte 4, 3, 5, 8, 4, 13, 3, 251
    .byte 4, 3, 5, 3, 3, 3, 3, 13, 3, 251
    .byte 4, 3, 5, 3, 3, 3, 3, 3, 1, 5, 1, 3, 3, 251
    .byte 2, 7, 1, 11, 1, 5, 2, 3, 2, 5, 1, 251
    .byte 2, 7, 1, 10, 2, 5, 3, 1, 3, 5, 1, 251
    .byte 2, 7, 1, 9, 3, 5, 7, 5, 1, 251
    .byte 40, 251
    .byte 40, 252

;; The colors' bar for <ShowText>, a block two columns wide and five rows high in one color.
;; Also: COLOR (PCJR83)
ColorBar:
    .byte 2
    .byte 219
    .byte 2, 119, 2, 119, 2, 119, 2, 119, 2, 252
