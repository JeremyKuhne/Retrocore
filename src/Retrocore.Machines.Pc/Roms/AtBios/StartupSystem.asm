; retrocore: style=strict

;; The tests of an IBM PC AT that follow those of the first 64K, in the BIOSes of 1985: the interrupts, the timer, all
;; of the memory, the keyboard, the disks, and what the services need set up. The last part starts the system.

;; Tests that both interrupt controllers' masks keep what is written, and that no interrupt comes while all are held
;; off.
;;
;; From here on, what a test finds wrong shows as a message with IBM's number for the error, and BP keeps which messages
;; there were.
;; Also: POST2 (PCAT86), C21 (PCAT86)
.proc TestInterruptControllers
    mov al, 10                          ; LINE_FEED
    call PrintCharacter
    call SetDataSegment
    sub bp, bp                          ; no errors yet
    cli
    mov al, 0
    out InterruptMask, al
    out SecondInterruptMask, al
    jmps *+2
    in al, InterruptMask
    mov ah, al
    in al, SecondInterruptMask
    or ah, al
    jnz BoardError
    mov al, $25
    out Checkpoint, al
    mov al, $FF
    out InterruptMask, al
    out SecondInterruptMask, al
    jmps *+2
    in al, InterruptMask
    mov ah, al
    in al, SecondInterruptMask
    add ax, 1                           ; $FFFF from both
    jnz BoardError
    mov [StrayInterrupt], al            ; 0
    mov al, $26
    out Checkpoint, al
    sti
    mov cx, 6628                        ; 0.1 seconds
    call WaitForRefreshes
    cmp byte [StrayInterrupt], 0
    jz TestWordOutput
    BoardError:
    mov byte [FactoryErrors], 5
    mov si, Error101Text-ROM_BASE
    HaltWithMessage:
    call ShowError
    cli
    hlt
.endproc

;; Tests that the board makes two writes of one of a word, with two of the page registers.
;; Also: D7 (PCAT86)
.proc TestWordOutput
    mov al, $27
    out Checkpoint, al
    mov ax, $AA55
    out DmaPage3, ax
    in al, DmaPage3
    xchg al, ah
    in al, DmaPage1
    cmp ax, $55AA
    jz TestNmi
    mov si, Error106Text-ROM_BASE
    jmps TestInterruptControllers::HaltWithMessage
.endproc

;; Tests that nothing raises the interrupt that can't be masked, which here is let through for a moment.
;; Also: D7_A (PCAT86)
.proc TestNmi
    mov al, ClockStatusD
    out CmosAddress, al
    mov cx, 7                           ; 0.1 milliseconds
    call WaitForRefreshes
    mov al, ClockStatusD+NMI_OFF
    out CmosAddress, al
    cmp byte [StrayInterrupt], 0
    jz TestTimer2
    mov al, $28
    out Checkpoint, al
    mov si, Error107Text-ROM_BASE
    jmps TestInterruptControllers::HaltWithMessage
.endproc

;; Tests that the timer's counter 2 keeps the count that is written, while its gate holds it.
;; Also: D7_C (PCAT86)
.proc TestTimer2
    mov al, $29
    out Checkpoint, al
    in al, BoardControl
    mov ah, al
    and al, $FC                         ; it doesn't count, and the speaker is off
    out BoardControl, al
    mov al, %10110000                   ; counter 2, two bytes, and one count
    out TimerControl, al
    jmps *+2
    mov ax, $AA55
    out Timer2, al
    jmps *+2
    mov al, ah
    out Timer2, al
    jmps *+2
    in al, Timer2
    xchg ah, al
    jmps *+2
    in al, Timer2
    cmp ax, $55AA
    jz TestTimer0
    mov si, Error108Text-ROM_BASE
    jmps TestInterruptControllers::HaltWithMessage
.endproc

;; Tests that the timer's counter 0 interrupts, and neither too early nor too late.
;; Also: D7_D (PCAT86)
.proc TestTimer0
    mov al, $2A
    out Checkpoint, al
    cli
    mov al, $FE                         ; the timer's only
    out InterruptMask, al
    mov al, %00010000                   ; counter 0, the low byte only, and one count
    out TimerControl, al
    mov cx, $002C*WAIT_SCALE            ; 44/1,193,182 of a second, and the loops to wait for it
    jmps *+2
.if ANY_SPEED
    mov al, $2C
.else
    mov al, cl
.endif
    out Timer0, al
    sti
    WaitForInterrupt:
    test byte [StrayInterrupt], 1
    jnz Interrupted
    loop WaitForInterrupt
    mov byte [FactoryErrors], 2
    ;; Also: D8_A (PCAT86)
    WrongSpeed:
    mov si, Error102Text-ROM_BASE
    jmp TestInterruptControllers::HaltWithMessage

    ; Of 255 now, so that none comes in 12 loops, and then one does.
    Interrupted:
    mov al, $2B
    out Checkpoint, al
    cli
    mov cl, 12
    mov al, $FF
    out Timer0, al
    mov byte [StrayInterrupt], 0
    mov al, $FE
    out InterruptMask, al
    sti
    WaitWithoutInterrupt:
    test byte [StrayInterrupt], 1
    jnz WrongSpeed
    loop WaitWithoutInterrupt
    sub cx, cx
    mov al, $2C
    out Checkpoint, al

    ; The interrupts may be there and yet be too slow, which is another error.
    WaitForSecond:
    test byte [StrayInterrupt], 1
    jnz SecondCame
    loop WaitForSecond
    mov si, Error103Text-ROM_BASE
    jmp TestInterruptControllers::HaltWithMessage
    SecondCame:
    cli
    mov al, $FF
    out InterruptMask, al

    ; As programs find it: a square wave from 65,536 counts, 18.2 times a second.
    mov al, $36
    out TimerControl, al
    jmps *+2
    mov al, 0
    out Timer0, al
    jmps *+2
    out Timer0, al
    sub cx, cx
    mov al, $2D
    out Checkpoint, al

    ; The keyboard's controller has had time to take everything.
    WaitForController:
    in al, KeyboardController
    test al, INPUT_FULL
    jz TestMemory
    loop WaitForController
    mov si, Error105Text-ROM_BASE
    jmp TestInterruptControllers::HaltWithMessage
.endproc

;; Tests all of the memory but the first 64K, in protected mode, and shows how far it is. A warm start leaves this out.
;;
;; The memory to test is what <SizeMemory> found, or what the settings say if that is more, so that memory that has
;; failed altogether is told of.
;; Also: E19 (PCAT86)
.proc TestMemory
    call SetDataSegment
    mov al, $2F
    out Checkpoint, al
    cmp word [RestartFlag], $1234
    jne Test
    jmp EndMemoryTest
    Test:
    mov al, $30
    out Checkpoint, al
    mov ax, 2*HIGH+CmosShutdown+NMI_OFF ; after the reset, go on at <EndMemoryTest>
    call WriteCmos
    mov sp, TEST_STACK
    mov ss, sp
    mov sp, TEST_STACK_TOP
    call EnterTestMode                  ; goes into protected mode
    mov al, $31
    out Checkpoint, al

    ; A stack at 0, with DS at the BIOS's variables.
    push 8
    pop es
    es
    mov word [SS_SELECTOR+DescriptorBase], 0
    es
    mov byte [SS_SELECTOR+DescriptorBaseHigh], 0
    mov si, SS_SELECTOR
    mov ss, si
    mov sp, SEGMENT_64K-2
    push 24
    pop ds
    mov al, BOARD_PARITY_ERROR          ; only parity errors on the board count
    out DmaPage0, al
    mov ax, 64                          ; the first 64K are done
    call ShowTested

    ; BX = all that was found, and DX = what is below $A0000.
    mov ax, (CmosFoundMemory+NMI_OFF)*HIGH+CmosFoundMemoryHigh+NMI_OFF
    call ReadCmos
    xchg ah, al
    call ReadCmos
    mov bx, [MemorySize]
    mov dx, bx
    add bx, ax
    mov al, CmosDiagnostics+NMI_OFF
    call ReadCmos
    test al, CMOS_POWER_LOST+CMOS_BAD_SUM
    jz SettingsGood
    jmps HaveSize
    ;; Also: E20B0 (PCAT86)
    SettingsGood:
    mov ax, (CmosMemory+NMI_OFF)*HIGH+CmosMemoryHigh+NMI_OFF
    call ReadCmos
    and al, $3F                         ; without the bits that ask for the factory's tests
    xchg ah, al
    call ReadCmos
    cmp dx, ax
    jz AsMuchAsSettings                 ; as the settings say
    push ax
    mov ax, BOTH*(CmosDiagnostics+NMI_OFF)
    call ReadCmos
    or al, CMOS_WRONG_MEMORY
    xchg al, ah
    call WriteCmos
    pop ax
    cmp dx, ax
    ja HaveSize                         ; more than the settings say
    ;; Also: E20B1 (PCAT86)
    AsMuchAsSettings:
    mov bx, ax                          ; take the settings', and add the memory above the first megabyte
    mov dx, ax
    mov ax, (CmosAddedMemory+NMI_OFF)*HIGH+(CmosAddedMemoryHigh+NMI_OFF)
    call ReadCmos
    xchg ah, al
    call ReadCmos
    mov cx, ax
    mov ax, (CmosFoundMemory+NMI_OFF)*HIGH+(CmosFoundMemoryHigh+NMI_OFF)
    call ReadCmos
    xchg ah, al
    call ReadCmos
    cmp cx, ax
    jz TakeLarger
    push ax
    mov ax, BOTH*(CmosDiagnostics+NMI_OFF)
    call ReadCmos
    or al, CMOS_WRONG_MEMORY
    xchg al, ah
    call WriteCmos
    pop ax
    ;; Also: SET_MEM1 (PCAT86)
    TakeLarger:
    cmp cx, ax
    ja AddIt
    mov cx, ax
    ;; Also: SET_MEM (PCAT86)
    AddIt:
    add bx, cx

    ; More than 512K below $A0000 is an adapter's.
    HaveSize:
    cmp dx, 513
    jb KeepCounts
    mov ax, BOTH*(CmosMemoryInfo+NMI_OFF)
    call ReadCmos
    or al, CMOS_640K
    xchg al, ah
    call WriteCmos
    ;; Also: NO_640 (PCAT86)
    KeepCounts:
    mov [ShiftState], bx                ; for the test alone: all the kilobytes

    ; Twice the same three words for the two passes, from the top: the blocks to test, of 64K; the kilobytes done; and
    ; the blocks below $A0000.
    shr bx, 6
    dec bx
    shr dx, 6
    push dx
    push 64
    push bx
    push dx
    push 64
    push bx

    ; ES and DS both start at 0.
    push 8
    pop es
    es
    mov word [ES_SELECTOR+DescriptorLimit], SEGMENT_64K
    es
    mov word [ES_SELECTOR+DescriptorBase], 0
    es
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 0
    es
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    es
    mov word [DS_SELECTOR+DescriptorLimit], SEGMENT_64K
    es
    mov word [DS_SELECTOR+DescriptorBase], 0
    es
    mov byte [DS_SELECTOR+DescriptorBaseHigh], 0
    es
    mov byte [DS_SELECTOR+DescriptorAccess], DATA_ACCESS
    sub al, al                          ; the address, for a message
    out SpareOffsetHigh, al
    out SpareOffset, al
    inc al
    out SpareBank, al
    ; Falls into <TestNextBlock>.
.endproc

;; The first pass: tests each block of 64K, and leaves the kilobytes below it in its first word.
;; Also: E21 (PCAT86)
.proc TestNextBlock
    push 8
    pop ds
    inc byte [DS_SELECTOR+DescriptorBaseHigh]
    inc byte [ES_SELECTOR+DescriptorBaseHigh]
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], 4
    jb CheckEnd
    mov al, BOARD_PARITY_ERROR+ADAPTER_PARITY_ERROR ; from 256K on, those of the adapters too
    out DmaPage0, al
    CheckEnd:
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], $0A
    ja TestIt                           ; after $0A0000
    pop cx
    pop bx
    pop ax                              ; the blocks below $A0000
    push ax
    push bx
    push cx
    cmp [DS_SELECTOR+DescriptorBaseHigh], al
    jb TestIt
    mov byte [DS_SELECTOR+DescriptorBaseHigh], $10 ; on at $100000
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $10
    ;; Also: NEXT (PCAT86)
    TestIt:
    mov al, [DS_SELECTOR+DescriptorBaseHigh]
    out SpareBank, al
    cmp byte [ES_SELECTOR+DescriptorBaseHigh], $FE ; the ROMs' again: the end
    je TestAddresses
    push 96
    pop ds
    push 72
    pop es
    mov al, $31
    out Checkpoint, al
    mov cx, $8000
    call TestMemoryBlock
    jz Good
    jmp KeepMemoryError
    ;; Also: N1 (PCAT86)
    Good:
    pop cx
    pop ax
    sub di, di
    stosw
    add ax, 64
    push ax
    push cx
    call ShowTested
    pop cx
    dec cx
    jcxz TestAddresses                  ; all done
    push cx
    jmps TestNextBlock
.endproc

;; The second pass: reads the word that each block got, which tells whether two blocks are one memory, and clears it.
;; Also: KB_LOOP3 (PCAT86)
.proc TestAddresses
    pop ax                              ; the first pass's
    pop ax
    mov cx, 16571                       ; a quarter second
    call WaitForRefreshes
    push 8
    pop es
    es
    mov byte [DS_SELECTOR+DescriptorBaseHigh], 0
    es
    mov word [DS_SELECTOR+DescriptorBase], 0
    sub al, al
    out SpareOffsetHigh, al
    out SpareOffset, al
    mov al, 1
    out SpareBank, al
    ;; Also: E21_A (PCAT86)
    NextBlock:
    mov al, $33
    out Checkpoint, al
    es
    add byte [DS_SELECTOR+DescriptorBaseHigh], 1
    es
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], $0A
    ja ReadIt
    pop cx
    pop bx
    pop ax
    push ax
    push bx
    push cx
    es
    cmp [DS_SELECTOR+DescriptorBaseHigh], al
    jb ReadIt
    ;; Also: NEXT_A2 (PCAT86)
    GoAboveMegabyte:
    es
    mov byte [DS_SELECTOR+DescriptorBaseHigh], $10
    ;; Also: NEXT_A (PCAT86)
    ReadIt:
    es
    mov al, [DS_SELECTOR+DescriptorBaseHigh]
    out SpareBank, al
    cmp al, $FE
    jz Done
    push 96
    pop ds
    sub di, di
    mov dx, [di]
    mov si, di                          ; offset 0, for a message
    sub ax, ax
    mov [di], ax
    mov cx, 6761                        ; 0.1 seconds, for the count to be seen and the refresh to run
    call WaitForRefreshes
    pop cx
    pop ax
    push ax
    push cx
    cmp ax, dx                          ; the kilobytes below this block
    mov ax, dx                          ; what was read, for a message
    jnz KeepMemoryError
    in al, BoardControl
    and al, PARITY_ERRORS
    jnz KeepMemoryError
    pop cx
    pop ax
    add ax, 64
    push ax
    push cx
    call ShowTested
    pop cx
    dec cx
    jcxz Done
    push cx
    jmps NextBlock
    ;; Also: KB_LOOP_3 (PCAT86)
    Done:
    mov al, $34
    out Checkpoint, al
    jmp ResetProcessor
.endproc

;; Keeps what is wrong with the memory in page registers, takes the size to be what was good, and resets the 80286.
;; <Checkpoint> says which test it was.
;; In: AX = the bits that were wrong, or what the word was, SI = the offset, the stack = the pass's three words
;; Also: E21A (PCAT86)
.proc KeepMemoryError
    out DmaPage3, al
    mov al, ah
    out DmaPage1, al
    mov ax, si
    out SpareOffset, al
    xchg ah, al
    out SpareOffsetHigh, al
    sub si, si
    stosw                               ; writes to memory again, for its parity
    in al, BoardControl
    out SpareStatus, al
    or al, PARITY_CHECKS_OFF
    out BoardControl, al
    and al, PARITY_CHECKS_ON
    out BoardControl, al
    pop ax                              ; the blocks that were left
    pop ax                              ; AX = the kilobytes that are good; BX = the blocks below $A0000
    pop bx
    shl bx, 6
    sub ax, bx
    jae KeepAdded                       ; it is above the first megabyte
    push 24
    pop ds
    add ax, bx
    mov [MemorySize], ax
    mov ax, BOTH*(CmosMemoryInfo+NMI_OFF)
    call ReadCmos
    and al, <(~CMOS_640K)
    xchg al, ah
    call WriteCmos
    xor ax, ax
    KeepAdded:
    mov cx, ax
    mov al, CmosFoundMemoryHigh+NMI_OFF
    call WriteCmos
    mov ah, cl
    mov al, CmosFoundMemory+NMI_OFF
    call WriteCmos
    mov ax, 3*HIGH+CmosShutdown+NMI_OFF ; after the reset, go on at <ReportMemoryError>
    call WriteCmos
    jmp ResetProcessor
.endproc

;; Shutdown 3: shows where the memory is bad and the bits that were wrong, or for 203 the word, as `aaaaaa bbbb 20x`.
;; The message is error 203 when two blocks are one memory, 202 when a block's own address lines failed, and 201
;; otherwise. Messages about parity errors follow.
;; Also: SHUT3 (PCAT86)
.proc ReportMemoryError
    call SetDataSegment
    mov byte [FactoryErrors+1], FAULT_MEMORY
    mov al, CARRIAGE_RETURN
    call PrintCharacter
    mov al, LINE_FEED
    call PrintCharacter
    in al, SpareBank
    call PrintByte
    in al, SpareOffsetHigh
    call PrintByte
    in al, SpareOffset
    call PrintByte
    mov al, ' '
    call PrintCharacter
    in al, DmaPage1
    call PrintByte
    in al, DmaPage3
    call PrintByte
    in al, Checkpoint
    cmp al, $33
    mov si, Error203Text-ROM_BASE
    jz Show
    mov si, Error202Text-ROM_BASE
    cmp al, $32
    jz Show
    mov si, Error201Text-ROM_BASE
    ;; Also: ERR2 (PCAT86)
    Show:
    call ShowError
    in al, SpareStatus
    test al, BOARD_PARITY_ERROR
    jz CheckAdapter
    push ax
    call ShowDash
    mov si, ParityCheck1Text-ROM_BASE
    call PrintMessage
    pop ax
    ;; Also: NMI_M1 (PCAT86)
    CheckAdapter:
    test al, ADAPTER_PARITY_ERROR
    jz EndMemoryTest
    call ShowDash
    mov si, ParityCheck2Text-ROM_BASE
    call PrintMessage
    ; Falls into <EndMemoryTest>.
.endproc

;; Shutdown 2, after <TestMemory>.
;; Also: SHUT2 (PCAT86), NMI_M2 (PCAT86)
.proc EndMemoryTest
    jmp TestProtectedMode
.endproc

;; Shutdown 7: a test of the protected mode failed, error 104, or, if <Checkpoint> is $35, the memory of the first
;; megabyte showed again above it, error 109.
;; Also: SHUT7 (PCAT86)
.proc ReportProtectedError
    call SetDataSegment
    in al, Checkpoint
    cmp al, $35
    mov si, Error109Text-ROM_BASE
    jz LowMemoryAgain
    ;; Also: SHUT7A (PCAT86)
    Protected:
    mov si, Error104Text-ROM_BASE
    or byte [FactoryErrors+1], FAULT_PROTECTED_MODE
    call ShowError
    jmps ClearCheckResults
    ;; Also: SHUT7B (PCAT86)
    LowMemoryAgain:
    call ShowError
    or byte [FactoryErrors+1], FAULT_LOW_MEMORY
    ; Falls into <ClearCheckResults>.
.endproc

;; Shutdown 6, after <TestProtectedMode>: clears the variables and page registers that the tests used.
;; Also: SHUT6 (PCAT86)
.proc ClearCheckResults
    call SetDataSegment
    sub ax, ax
    mov [ShiftState], ax                ; it has been the size of the memory
    mov cx, $000E
    mov dx, DmaPage2+1
    ;; Also: CLR_LOOP (PCAT86)
    Clear:
    sub al, al
    out dx, al
    inc dx
    loop Clear
    mov al, $35
    out Checkpoint, al
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jnz NotFactory
    jmp StartVectors
    ;; Also: F7_A (PCAT86)
    NotFactory:
    cmp byte [RestartFlag], $64
    jnz TestKeyboard
    jmp StartVectors
.endproc

;; Tests the keyboard: the line of its clock, its own test, and that no key is stuck. The factory's machines have none.
;; Also: F7_B (PCAT86)
.proc TestKeyboard
    mov al, $36
    out Checkpoint, al
    cli
    cmp word [RestartFlag], $1234
    jz TestClock
    cmp byte [RestartFlag], KEYBOARD_WELL ; it said so in <FindDisplayRom>
    jz TestClock

    ; Otherwise wait for what the keyboard sends after its power came on.
    mov al, KEYBOARD_ON
    call SendToController
    mov bh, 4
    ;; Also: LOOP1 (PCAT86)
    WaitForFirst:
    call WaitForController
    jnz TestClock
    dec bh
    jnz WaitForFirst
    TestClock:
    mov al, KEYBOARD_OFF
    call SendToController
    in al, KeyboardData
    mov al, READ_TEST_INPUTS
    call SendToController               ; its answer has the keyboard's clock, which is low while the keyboard is off
    call WaitForController
    in al, KeyboardData
    test al, KEYBOARD_CLOCK
    jz ResetIt
    or byte [FactoryErrors+1], FAULT_KEYBOARD_CLOCK
    mov si, Error304Text-ROM_BASE
    jmps Show
    ;; Also: G11 (PCAT86)
    ResetIt:
    call ResetKeyboard
    jcxz NoAnswer
    mov al, $37
    out Checkpoint, al
    cmp bl, KEYBOARD_WELL
    jne NoAnswer
    mov al, $38
    out Checkpoint, al
    mov al, KEYBOARD_ON
    call SendToController
    mov cx, 6628                        ; 0.1 seconds, in which nothing may come
    call WaitForRefreshes
    in al, KeyboardController
    test al, OUTPUT_FULL
    je StartVectors
    mov al, $39
    out Checkpoint, al
    in al, KeyboardData                 ; the stuck key's code
    call PrintByte
    jmps KeyboardError

    ; Without the right answer from the keyboard, have the controller test the lines to it, to tell which of them
    ; failed.
    NoAnswer:
    cli
    mov al, TEST_KEYBOARD_LINES
    out KeyboardController, al
    sub cx, cx
    mov bh, 5
    WaitForResult:
    in al, KeyboardController
    test al, OUTPUT_FULL
    loope WaitForResult
    jnz HaveResult
    dec bh
    jnz WaitForResult
    mov si, Error303Text-ROM_BASE
    jmps Show
    HaveResult:
    in al, KeyboardData
    cmp al, 0
    jz KeyboardError
    or byte [FactoryErrors+1], FAULT_KEYBOARD_OR_SYSTEM
    mov si, Error303Text-ROM_BASE
    jmps Show
    KeyboardError:
    mov si, Error301Text-ROM_BASE
    or byte [FactoryErrors+1], FAULT_KEYBOARD
    Show:
    call ShowError
    ; Falls into <StartVectors>.
.endproc

;; Sets the interrupts' vectors that the tests used to the services, and lets the keyboard work.
;; Also: F7 (PCAT86)
.proc StartVectors
    mov al, $3A
    out Checkpoint, al
    mov al, $FF
    out InterruptMask, al
    cli
    mov al, WRITE_COMMAND_BYTE
    call SendToController
    mov al, $45                         ; interrupts, tested, the lock with effect, and the older scan codes
    out KeyboardData, al
    mov ah, A20_OFF                     ; as on an 8088, addresses go round at the first megabyte
    call SetA20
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
    sub ax, ax
    mov es, ax
    mov cx, 8
    push cs
    pop ds
    mov si, SecondVectorTable-ROM_BASE
    mov di, SecondInterruptsVector
    ;; Also: F7A1 (PCAT86)
    NextSecond:
    movsw
    inc di
    inc di
    loop NextSecond
    sub ax, ax
    mov ds, ax
    mov word [NmiVector], OldNmi-ROM_BASE
    mov word [PrintScreenVector], OldPrintScreen-ROM_BASE
    mov word [BasicVector+2], $F600     ; Cassette BASIC, whose offset is 0
.if VERSION = 3
    mov word [FontVector+2], 0          ; no shapes of characters from 128
.endif

    ; Vectors $60 to $67 are for programs, which find 0 there.
    mov di, $60*4
    mov cx, 16
    ;; Also: F7A2 (PCAT86)
    ClearVector:
    mov word [di], 0
    add di, 2
    loop ClearVector
    call SetDataSegment
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jnz ResetDisk
    es
    mov word [TimerVector], BlinkInterrupt-ROM_BASE ; the factory's light goes on and off
    mov al, $FE
    out InterruptMask, al
    ResetDisk:
    sti

    ; On a warm start the fixed disk's controller may be at work.
    cmp word [RestartFlag], $1234
    jnz TestDiskette
    mov cx, $00FF
    mov dx, DiskControl
    mov al, 4
    out dx, al
    ;; Also: F9_A (PCAT86)
    WaitForReset:
    loop WaitForReset
    sub al, al
    out dx, al
    ; Falls into <TestDiskette>.
.endproc

;; Tests the first diskette drive, if there is one: the controller's reset, and that the head goes to track 1 and to
;; track 34. The factory's machines don't.
;; Also: F9A (PCAT86)
.proc TestDiskette
    mov al, $3C
    out Checkpoint, al
    mov al, 2                           ; 250,000 bits a second
    mov dx, DisketteRate
    out dx, al
    test byte [Equipment], 1
    jz StartBuffers
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jz StartBuffers
    in al, InterruptMask
    jmps *+2
    and al, $BF                         ; the diskette's interrupt may come
    out InterruptMask, al
    mov ah, 0                           ; reset the controller
    mov dl, ah
    int $13
    test ah, $FF
    jnz DisketteError
    mov dx, DisketteControl
    mov al, $1C                         ; drive 0's motor on
    out dx, al
    sub cx, cx                          ; a second
    call WaitForRefreshes
    xor di, di                          ; drive 0
    mov ch, 1
    mov byte [DrivesAtHome], 0          ; the head's place isn't known
    or byte [WaitState], 1              ; tells <WaitForHead> not to wait by the clock's interrupts, which aren't on yet
    call MoveHead
    jc DisketteError
    mov ch, 34
    call MoveHead
    jnc MotorOff
    DisketteError:
    or byte [FactoryErrors+1], FAULT_DISKETTE
    mov si, Error601Text-ROM_BASE
    call ShowError
    MotorOff:
    and byte [WaitState], $FE
    mov al, $0C
    mov dx, DisketteControl
    out dx, al
    ; Falls into <StartBuffers>.
.endproc

;; Sets up the keyboard's buffer and the times to wait for printers and serial adapters, and lets the timer interrupt.
;; Also: F15 (PCAT86)
.proc StartBuffers
    mov byte [StrayInterrupt], 0
    mov si, KeyBuffer
    mov [KeyBufferHead], si
    mov [KeyBufferTail], si
    mov [KeyBufferStart], si
    add si, 32
    mov [KeyBufferEnd], si
    mov di, PrinterTimeouts
    push ds
    pop es
    mov ax, $1414                       ; 20 for each printer
    stosw
    stosw
    mov ax, $0101                       ; 1 for each serial adapter
    stosw
    stosw
    in al, InterruptMask
    and al, $FE
    jmps *+2
    out InterruptMask, al
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jnz ReportSettings
    jmp StartDisks
.endproc

;; Shows what was found wrong with the settings: errors 161 to 164. Sees whether the clock goes: an update of its time
;; has to begin and to end.
;; Also: B1_OK (PCAT86)
.proc ReportSettings
    mov al, CmosDiagnostics+NMI_OFF
    call ReadCmos
    mov si, Error161Text-ROM_BASE
    test al, CMOS_POWER_LOST
    jnz ShowSettingsError
    mov si, Error162Text-ROM_BASE
    test al, CMOS_BAD_SUM+CMOS_BAD_SETTINGS
    jz TestClock
    ;; Also: B1_ER (PCAT86)
    ShowSettingsError:
    call ShowError
    or bp, $8000                        ; for <WaitForF1>: the settings' message was shown
    jmps ReportDisplay
    ;; Also: C_OK (PCAT86)
    TestClock:
    mov bl, 4*WAIT_SCALE                ; times 65,536 reads, over a second
    ;; Also: D_OK (PCAT86)
    WaitAgain:
    sub cx, cx
    ;; Also: E_OK (PCAT86)
    WaitForUpdate:
    mov al, ClockStatusA+NMI_OFF
    call ReadCmos
    test al, $80
    jnz UpdateBegan
    loop WaitForUpdate
    dec bl
    jnz WaitAgain
    ;; Also: F_OK (PCAT86)
    ClockError:
    mov si, Error163Text-ROM_BASE
    call ShowError
    mov ax, BOTH*CmosDiagnostics+NMI_OFF
    call ReadCmos
    or al, CMOS_BAD_TIME
    xchg al, ah
    call WriteCmos
    jmps CheckMemorySize
    ;; Also: G_OK (PCAT86)
    UpdateBegan:
    mov cx, 800*WAIT_SCALE              ; reads, longer than an update
    ;; Also: I_OK (PCAT86)
    WaitForEnd:
    mov al, ClockStatusA+NMI_OFF
    call ReadCmos
    test al, $80
    loopne WaitForEnd
    jcxz ClockError
    ;; Also: H_OK (PCAT86)
    CheckMemorySize:
    mov al, CmosDiagnostics+NMI_OFF
    call ReadCmos
    test al, CMOS_WRONG_MEMORY
    jz ReportDisplay
    mov si, Error164Text-ROM_BASE
    call ShowError
    ; Falls into <ReportDisplay>.
.endproc

;; Shows that the display failed, which <ReportDisplayError> knew: error 401 or 501.
;; Also: H_OK1A (PCAT86)
.proc ReportDisplay
    cmp byte [FactoryErrors], $0C
    mov si, Error401Text-ROM_BASE
    jz Show
    cmp byte [FactoryErrors], $0D
    jnz TestDiskAdapter
    mov si, Error501Text-ROM_BASE
    ;; Also: H_OK1B (PCAT86)
    Show:
    call ShowError
    ; Falls into <TestDiskAdapter>.
.endproc

;; Looks for the adapter for diskettes and fixed disks. It has an identity at one port. The registers of a fixed disk's
;; controller keep $55 and $AA, too. Without such an adapter, or when it fails, there is error 601.
;; Also: J_OK (PCAT86)
.proc TestDiskAdapter
    mov dx, $03F1
    in al, dx
    and al, %11111000
    cmp al, %01010000                   ; the adapter's identity
    jz Found
    mov dx, $05F7
    in al, dx
    and al, %11110000
    cmp al, %10100000                   ; an adapter's that has only fixed disks
    jz DiskAdapterError
    mov bl, $0F
    sub cx, cx
    mov dx, DiskCommand
    ;; Also: J_OK1 (PCAT86)
    WaitWhileBusy:
    in al, dx
    test al, $80
    jz TestRegister
    loop WaitWhileBusy
    dec bl
    jnz WaitWhileBusy
    and al, $0C                         ; no data is waiting or was corrected
    jz Found
    jmps DiskAdapterError
    ;; Also: J_OK2 (PCAT86)
    TestRegister:
    mov dx, DiskCylinder
    mov al, $55
    out dx, al
    jmps *+2
    in al, dx
    cmp al, $55
    jnz DiskAdapterError
    mov al, $AA
    out dx, al
    jmps *+2
    in al, dx
    cmp al, $AA
    jz Found
    ;; Also: J_FAIL (PCAT86)
    DiskAdapterError:
    or byte [FactoryErrors+1], FAULT_DISKETTE
    mov si, Error601Text-ROM_BASE
    call ShowError
    jmps StartDisks
    ;; Also: J_OK3 (PCAT86)
    Found:
    or byte [LastDataRate], COMBINED_ADAPTER
    mov al, $3D
    out Checkpoint, al
    call SetUpDiskettes
    call SetDataSegment
    mov ah, [DriveStates+1]
    or ah, ah                           ; is there a second diskette drive?
    jz StartDisks
    or byte [Equipment], $40
    mov ah, $FF                         ; for <StartDisks>: there is
    ; Falls into <StartDisks>.
.endproc

;; Compares the second diskette drive with the settings, and sets up the fixed disks if the settings have any.
;; In: AH = $FF when there is a second diskette drive, or 0. Coming from <StartBuffers> or after error
;;     601, AH has neither
;; Also: F15C (PCAT86)
.proc StartDisks
    mov al, CmosDiagnostics+NMI_OFF
    call ReadCmos
    test al, CMOS_POWER_LOST+CMOS_BAD_SUM
    jnz StartRoms
    mov al, CmosDiskettes+NMI_OFF
    call ReadCmos
    and al, $0F
    cmp al, ah
    je SetUpFixedDisks                  ; neither has one
    and al, ah
    jnz SetUpFixedDisks
    call MarkBadSettings
    SetUpFixedDisks:
    mov al, $3E
    out Checkpoint, al
    mov al, CmosDisks+NMI_OFF
    call ReadCmos
    cmp al, 0
    jz StartRoms
    call SetUpDisks
    ; Falls into <StartRoms>.
.endproc

;; Looks for ROMs on adapters, from $C8000 to $DFFFF, and lets each set itself up.
;; Also: ROM_SCAN1 (PCAT86), ROM_SCAN (PCAT86)
.proc StartRoms
    sti
    mov al, $3B
    out Checkpoint, al
    call SetDataSegment
    mov al, 10
    call PrintCharacter

    ; The second DMA controller has no request, and its channel 4, the first controller, is on.
    sub al, al
    out $D2, al
    jmps *+2
    out SecondDmaMask, al
    mov dx, $C800
    ;; Also: ROM_SCAN2 (PCAT86)
    NextRom:
    mov ds, dx
    push di
    mov di, $AA55
    sub bx, bx
    mov ax, [bx]
    cmp ax, di
    pop di
    jnz Skip
    call StartRom
    jmps IsLast
    ;; Also: NEXT_ROM (PCAT86)
    Skip:
    add dx, $0080
    ;; Also: ARE_WE_DONE (PCAT86)
    IsLast:
    cmp dx, $E000
    jl NextRom
    call SetDataSegment

    ; See whether the keyboard is locked: error 302.
    in al, KeyboardController
    and al, CONTROLLER_UNLOCKED
    jz KeyboardLocked
    jmps FindPorts
    ;; Also: KEY1 (PCAT86)
    KeyboardLocked:
    or byte [FactoryErrors+1], FAULT_KEYBOARD_LOCKED
    mov si, Error302Text-ROM_BASE
    call ShowError
    ; Falls into <FindPorts>.
.endproc

;; Finds the printer adapters, which keep a byte that is written, and the serial adapters, whose 8250s have five bits
;; that are 0.
;; Also: KEY10 (PCAT86)
.proc FindPorts
    mov di, PossiblePrinters-ROM_BASE
    mov si, 0
    NextPrinter:
    cs
    mov dx, [di]
    mov al, $AA
    out dx, al
    jmps *+2
    push ds                             ; changes what is on the bus
    in al, dx
    pop ds
    cmp al, $AA
    jne NotThere
    mov [si+PrinterPorts], dx
    inc si
    inc si
    NotThere:
    inc di
    inc di
    cmp di, PossiblePrinters-ROM_BASE+6
    jne NextPrinter
    mov bx, 0
    mov dx, $03FA                       ; the number of the interrupt that waits
    in al, dx
    test al, $F8
    jnz SecondSerial
    mov word [bx+SerialPorts], $03F8
    inc bx
    inc bx
    SecondSerial:
    mov dx, $02FA
    in al, dx
    test al, $F8
    jnz KeepCounts
    mov word [bx+SerialPorts], $02F8
    inc bx
    inc bx
    KeepCounts:
    mov ax, si                          ; twice the printers, to bits 6 and 7
    mov cl, 3
    ror al, cl
    or al, bl                           ; twice the serial adapters, in bits 1 to 3
    mov [Equipment+1], al
    call SetTimeOfDay                   ; the time of day
    ; Falls into <TestMath>.
.endproc

;; Finds an 80287, by the words that it writes for its control and its status after a reset.
.proc TestMath
    mov al, $40
    out Checkpoint, al
    mov di, FarPointer
    xor ax, ax
    mov [di], ax
    esc 28, bx                          ; FNINIT
    jmps *+2
    esc 15, [di]                        ; FNSTCW [DI]
    pusha                               ; gives it time
    popa
    and word [di], $1F3F
    cmp word [di], $033F
    jne CompareSettings
    wait
    esc 47, [di]                        ; FNSTSW [DI]
    pusha
    popa
    test word [di], $B8BF
    jnz CompareSettings
    in al, SecondInterruptMask
    and al, $DF
    mov ah, 2                           ; it is there, for <Equipment>
    out SecondInterruptMask, al
    ;; Also: NO_287 (PCAT86)
    CompareSettings:
    mov al, [Equipment]
    and al, 2
    cmp al, ah
    je AsSettings
    xor byte [Equipment], 2
    call MarkBadSettings
    ;; Also: OK_287 (PCAT86)
    AsSettings:
    mov word [ShiftState], 0
    in al, InterruptMask
    and al, $FC
    jmps *+2
    out InterruptMask, al

    ; Ask the keyboard what it is, for <KeyboardInterrupt> to read.
    mov byte [FactoryErrors], 0
    mov byte [KeyboardType], READING_IDENTITY+NUM_LOCK_WANTED
    mov al, READ_IDENTITY
    call SendToKeys
    mov cx, 1658                        ; 25 milliseconds
    call WaitForRefreshes
    and byte [KeyboardType], $1F

    ; When the settings have one fixed disk, see whether there is a second one.
    cmp byte [DiskCount], 2
    je SettingsChecked
    mov ah, $10
    mov dl, $81
    inc byte [DiskCount]                ; or the services wouldn't take it
    int $13
    dec byte [DiskCount]
    jc SettingsChecked
    call MarkBadSettings

    ; Without errors go on. Otherwise beep twice, and wait for F1.
    SettingsChecked:
    or bp, bp
    je EndTests
    cmp byte [RestartFlag], $64
    mov dx, 2
    jnz WaitForF1
    mov byte [FactoryErrors], $AA       ; tells the factory's device that something failed
    in al, KeyboardController
    and al, CONTROLLER_UNLOCKED
    jnz EndTests
    mov dx, 5                           ; five beeps if it is the lock
    ; Falls into <WaitForF1>.
.endproc

;; Beeps, and waits for F1 after an error.
;; In: DL = the short beeps, BP = which messages there were
;; Also: ERR_WAIT (PCAT86)
.proc WaitForF1
    call ErrorBeeps
    mov al, CmosDiagnostics
    call ReadCmos
    test al, CMOS_BAD_SETTINGS
    jz CheckLock
    test bp, $8000
    jnz CheckLock                       ; <ReportSettings> has shown it
    mov si, Error162Text-ROM_BASE
    call PrintMessage
    ;; Also: ERR_WKEY (PCAT86)
    CheckLock:
    in al, KeyboardController
    and al, CONTROLLER_UNLOCKED
    jnz ShowResume
    mov si, UnlockText-ROM_BASE
    call PrintMessage
    ;; Also: ERR_WAIT2 (PCAT86)
    ShowResume:
    mov si, ResumeText-ROM_BASE
    call PrintMessage
    mov ah, 1                           ; sets up the printer, for the screen to be printed
    sub dx, dx
    int $17
    ;; Also: ERR_WAIT1 (PCAT86)
    WaitForKey:
    mov al, $3F
    out Checkpoint, al
    mov ah, 0
    int $16
    cmp ah, $3B                         ; F1
    jne WaitForKey
    ; Falls into <EndTests>.
.endproc

;; Starts the tests again on the factory's machines. Otherwise it beeps once, clears the screen and what the tests used,
;; and starts the system.
;; Also: F15A_0 (PCAT86)
.proc EndTests
    test byte [BoardJumpers], NO_FACTORY_JUMPER
    jnz Beep
    jmp TestProcessor
    Beep:
    cmp byte [RestartFlag], $64
    jz ClearScreen
    mov dx, 1
    call ErrorBeeps
    ClearScreen:
    call SetTimeOfDay
    sub ah, ah
    mov al, [DisplayMode]
    int $10
    mov cx, 500                         ; words: about half of the table that was at <TestIdt>
    mov di, TestIdt
    sub ax, ax
    mov es, ax
    ;; Also: F20_A (PCAT86)
    ClearNext:
    es
    mov [di], ax
    add di, 2
    loop ClearNext
    mov ax, INTERRUPT_VECTORS
    mov ss, ax
    mov sp, STARTUP_STACK_TOP
    in al, InterruptMask                ; the second controller's interrupts may come
    and al, $FB
    jmps *+2
    out InterruptMask, al
    cmp byte [RestartFlag], $64
    jnz LastRom
    jmps StartSystem
    ;; Also: END_287 (PCAT86)
    LastRom:
    in al, SecondInterruptMask          ; interrupt 9, which the second controller has as its number 1
    and al, $FD
    jmps *+2
    out SecondInterruptMask, al
    mov al, $41
    out Checkpoint, al
    mov al, ClockStatusD+NMI_OFF        ; the interrupt that can't be masked stays off
    out CmosAddress, al
    mov byte [RestartFlag], 0

    ; A ROM at $E0000 is one of 64K, on the board.
    mov ax, $E000
    mov es, ax
    sub di, di
    es
    mov ax, [di]
    push bx                             ; changes what is on the bus
    pop bx
    cmp ax, $AA55
    pushf
    es                                  ; gives a memory there a good parity
    mov [di], ax
    in al, BoardControl
    or al, PARITY_CHECKS_OFF
    out BoardControl, al
    and al, PARITY_CHECKS_ON
    out BoardControl, al
    popf
    jnz StartSystem
    push ds
    push es
    pop ds
    sub bx, bx
    call ChecksumRom
    pop ds
    jnz StartSystem
    mov al, ClockStatusD
    out CmosAddress, al
    in al, BoardControl
    and al, PARITY_CHECKS_ON
    out BoardControl, al
    mov word [FarPointer], 3            ; its first instruction
    mov [FarPointerSegment], es
    mov al, $42
    out Checkpoint, al
    callf [FarPointer]
    ; Falls into <StartSystem>.
.endproc

;; Shutdown 4: starts the system from a disk.
;; Also: SHUT4 (PCAT86)
.proc StartSystem
    mov al, ClockStatusD
    out CmosAddress, al
    in al, BoardControl
    and al, PARITY_CHECKS_ON
    out BoardControl, al
    mov al, $43
    out Checkpoint, al
    sti
    int $19
    hlt
.endproc

;; Shows 15 spaces and a dash, before a message.
;; Also: PADING (PCAT86)
.proc ShowDash
    mov cx, 15
    ;; Also: PAD1 (PCAT86)
    Next:
    mov al, ' '
    call PrintCharacter
    loop Next
    mov al, '-'
    call PrintCharacter
    ret
.endproc

;; Shows how many kilobytes have been tested, at the screen's top.
;; In: AX = the kilobytes
;; Keeps: AX
;; Also: PRT_OK (PCAT86)
.proc ShowTested
    push ax
    mov bx, 10
    mov cx, 5
    sub di, di
    ;; Also: PRT_DIV (PCAT86)
    NextDigit:
    xor dx, dx
    div bx
    or dl, $30                          ; the character, from the last to the first
    push dx
    loop NextDigit
    mov cx, 5
    ;; Also: PRT_DEC (PCAT86)
    ShowDigit:
    pop ax
    call PrintProtected
    inc di
    loop ShowDigit
    mov cx, 7
    mov si, KbOkText-ROM_BASE
    ;; Also: PRT_LOOP (PCAT86)
    ShowText:
    cs
    mov al, [si]
    inc si
    call PrintProtected
    inc di
    loop ShowText
    pop ax
    ret
.endproc

;; What follows the kilobytes.
;; Also: F3B (PCAT86)
KbOkText:
    .byte " KB OK"
    .byte ' '

;; The ports that a printer can have: on the monochrome adapter, and on a printer adapter set to the first or the
;; second.
;; Also: F4 (PCAT86)
PossiblePrinters:
    .word $03BC
    .word $0378
    .word $0278
