; retrocore: style=strict

;; The tests of an IBM PC AT that follow those of the first 64K, in the BIOS of January 10, 1984: the interrupts, the
;; timer, all of the memory, the keyboard, the disks, and what the services need set up. The last part starts the
;; system.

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
    sub cx, cx                          ; 0.2 seconds or so for the display
    Wait:
    loop Wait                           ; no interrupt may come
    WaitMore:
    loop WaitMore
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
    jmps *+2
    in al, DmaPage1
    cmp ax, $55AA
    jz TestNmi
    mov si, Error106Text-ROM_BASE
    jmps TestInterruptControllers::HaltWithMessage
.endproc

;; Tests that nothing raises the interrupt that can't be masked, which here is let through for a moment.
;; Also: D7_A (PCAT86)
.proc TestNmi
    ; See whether <Checkpoint>'s page register and the clock's memory keep the other's lines.
    sub al, al
    out Checkpoint, al
    mov al, $0F
    out CmosAddress, al
    mov cx, $00FF
    ;; Also: D7_B (PCAT84)
    Wait:
    loop Wait
    mov al, $8F
    out CmosAddress, al
    in al, Checkpoint
    or al, al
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
    jmps *+2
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
    mov cx, $16*2
    jmps *+2
    mov al, cl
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
    ;; Also: D11 (PCAT86)
    WaitForSecond:
    test byte [StrayInterrupt], 1       ; the timer's interrupt sets it
    jnz SecondCame
    loop WaitForSecond
    mov si, Error103Text-ROM_BASE
    jmp TestInterruptControllers::HaltWithMessage
    SecondCame:
    cli
    mov al, $FF                         ; all off again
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

    ; The keyboard's controller must take the last byte.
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
    cmp word [RestartFlag], $1234       ; after a restart the memory isn't tested
    jne Test
    jmp EndMemoryTest
    Test:
    mov al, $30
    out Checkpoint, al
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    mov al, 2                           ; after the reset, go on at <AfterMemoryTest>
    jmps *+2
    out CmosData, al
    mov sp, TEST_STACK
    mov ss, sp
    mov sp, TEST_STACK_TOP
    call EnterTestMode                  ; goes into protected mode
    mov al, $31
    out Checkpoint, al
    mov ax, GDT_SELECTOR
    mov es, ax

    ; A stack at 0, with DS at the BIOS's variables.
    es
    mov word [SS_SELECTOR+DescriptorBase], 0
    es
    mov byte [SS_SELECTOR+DescriptorBaseHigh], 0
    mov si, SS_SELECTOR
    mov ss, si
    mov sp, SEGMENT_64K-2
    mov ax, DATA_SELECTOR
    mov ds, ax
    mov al, BOARD_PARITY_ERROR          ; only parity errors on the board count
    out DmaPage0, al
    mov ax, 16*4                        ; the first 64K are done
    push ax
    jmp ShowTested

    ; BX = all that was found: the memory below 1 MB, and what is above it.
    CompareSettings:
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    push ax
    mov al, CmosFoundMemoryHigh+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg ah, al
    mov al, CmosFoundMemory+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    mov bx, [MemorySize]
    add bx, ax
    mov [ShiftState], bx
    pop ax
    test al, $C0                        ; the settings are bad
    jz SettingsGood
    jmp HaveSize
    ;; Also: E20B0 (PCAT86)
    SettingsGood:
    mov al, CmosMemoryHigh+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg ah, al
    mov al, CmosMemory+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp [MemorySize], ax                ; as much as the settings say
    jz AsMuchAsSettings                 ; as the settings say
    push ax
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    or al, CMOS_WRONG_MEMORY
    xchg al, ah
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    out CmosData, al
    pop ax
    cmp [MemorySize], ax
    ;; Also: E20B1 (PCAT86)
    AsMuchAsSettings:
    ja HaveSize                         ; more than the settings say
    mov bx, ax                          ; take the settings', and add the memory above the first megabyte
    cmp ax, 513
    jb KeepCounts
    mov al, CmosMemoryInfo+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    or al, CMOS_640K
    xchg al, ah
    mov al, CmosMemoryInfo+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    out CmosData, al
    ;; Also: NO_640 (PCAT86)
    KeepCounts:
    mov al, CmosAddedMemoryHigh+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg ah, al
    mov al, CmosAddedMemory+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    mov cx, ax
    mov al, CmosFoundMemoryHigh+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    xchg ah, al
    mov al, CmosFoundMemory+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp cx, ax
    jz TakeLarger
    push ax
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    or al, CMOS_WRONG_MEMORY
    xchg al, ah
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    out CmosData, al
    pop ax
    ;; Also: SET_MEM1 (PCAT86)
    TakeLarger:
    cmp cx, ax
    ja AddIt                            ; the larger of the two
    mov cx, ax
    ;; Also: SET_MEM (PCAT86)
    AddIt:
    add bx, cx
    mov [ShiftState], bx                ; for the test alone: all the kilobytes

    ; The blocks of 64K that are left, and the two segments that they are tested through.
    HaveSize:
    sub bx, 64
    mov cl, 6
    shr bx, cl
    push bx
    mov ax, GDT_SELECTOR
    mov es, ax
    es
    mov word [ES_SELECTOR+DescriptorLimit], SEGMENT_64K
    es
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    es
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 0
    es
    mov word [ES_SELECTOR+DescriptorBase], 0
    es
    mov word [DS_SELECTOR+DescriptorLimit], SEGMENT_64K
    es
    mov byte [DS_SELECTOR+DescriptorAccess], DATA_ACCESS
    es
    mov byte [DS_SELECTOR+DescriptorBaseHigh], 0
    es
    mov word [DS_SELECTOR+DescriptorBase], 0
    sub al, al                          ; the address, for a message
    out SpareOffsetHigh, al
    out SpareOffset, al
    inc al
    out SpareBank, al
    ; Falls into <TestNextBlock>.
.endproc

;; The first pass: tests each block of 64K, and leaves the number of its kilobytes in its first word.
;; Also: E21 (PCAT86)
.proc TestNextBlock
    mov ax, GDT_SELECTOR
    mov ds, ax
    inc byte [DS_SELECTOR+DescriptorBaseHigh] ; the next 64K
    inc byte [ES_SELECTOR+DescriptorBaseHigh]
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], 4 ; from 256K on parity errors may be those of an adapter
    jb CheckEnd
    push ds
    mov ax, DATA_SELECTOR
    mov ds, ax
    mov al, [BoardJumpers]
    pop ds
    test al, BOARD_MEMORY_256K
    jnz CheckEnd                        ; unless the board has only 256K
    mov al, ADAPTER_PARITY_ERROR
    out DmaPage0, al
    CheckEnd:
    mov al, CmosMemoryInfo+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], 8
    jb Check640K
    xchg al, ah
    mov al, ADAPTER_PARITY_ERROR        ; from 512K on they are
    out DmaPage0, al
    xchg al, ah
    ;; Also: E12_A (PCAT84)
    Check640K:
    test al, CMOS_640K
    jz Check512K
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], $0A ; after 640K, or after 512K, comes the memory from 1 MB
    jnz CheckLast
    jmps GoAboveMegabyte
    nop
    ;; Also: E12_B (PCAT84)
    Check512K:
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], 8
    jnz CheckLast
    ;; Also: E12_C (PCAT84)
    GoAboveMegabyte:
    mov byte [DS_SELECTOR+DescriptorBaseHigh], $10 ; on at $100000
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $10
    ;; Also: NEXT1 (PCAT84)
    CheckLast:
    mov al, [DS_SELECTOR+DescriptorBaseHigh]
    out SpareBank, al
    cmp byte [ES_SELECTOR+DescriptorBaseHigh], $FE ; the last there can be
    jnz TestIt
    jmps TestAddresses
    nop
    ;; Also: NEXT (PCAT86)
    TestIt:
    mov ax, DS_SELECTOR
    mov ds, ax
    mov ax, ES_SELECTOR
    mov es, ax
    mov al, $31
    out Checkpoint, al
    mov cx, $2000*4
    call TestMemoryBlock                ; BX = 0 and zero = set when it is good
    jz Good
    jmp KeepMemoryError
    ;; Also: N1 (PCAT86)
    Good:
    pop cx
    pop ax
    sub di, di
    stosw                               ; the block is left at 0
    add ax, 16*4                        ; the kilobytes that are done
    push ax
    push cx
    ; Falls into <ShowTested>.
.endproc

;; Shows how many kilobytes have been tested.
;; Also: PRT_SIZ (PCAT84)
.proc ShowTested
    push ax

    ; Show the kilobytes, five digits.
    mov bx, 10
    mov cx, 5
    sub di, di
    ;; Also: DECIMAL_LOOP (PCAT84)
    NextDigit:
    xor dx, dx
    div bx
    or dl, $30
    push dx
    loop NextDigit
    mov cx, 5
    ;; Also: PRT_DEC_LOOP (PCAT84)
    ShowDigit:
    pop ax
    call PrintProtected
    inc di
    loop ShowDigit
    mov cx, 6
    mov si, KbOkText-ROM_BASE
    ;; Also: KB_LOOP (PCAT84)
    ShowText:
    cs
    mov al, [si]
    inc si
    call PrintProtected
    inc di
    loop ShowText
    pop ax
    cmp ax, 16*4                        ; at the first 64K go on with the settings
    jnz Shown
    jmp TestMemory::CompareSettings
    ;; Also: KB_LOOP1 (PCAT84)
    Shown:
    pop cx
    pop ax
    loop GoOn
    jmps TestAddresses
    nop
    ;; Also: KB_LOOP2 (PCAT84)
    GoOn:
    push ax
    push cx
    jmp TestNextBlock
.endproc

;; The second pass: reads the word that each block got, which tells whether two blocks are one memory, and clears it.
;; Also: KB_LOOP3 (PCAT86)
.proc TestAddresses
    ; The second pass: each block must still be 0, as it is another's if it isn't.
    mov ax, 64
    push ax
    mov ax, DATA_SELECTOR
    mov ds, ax
    mov bx, [ShiftState]
    sub bx, 64
    mov cl, 6
    shr bx, cl
    push bx
    mov ax, GDT_SELECTOR
    mov es, ax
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
    mov al, CmosMemoryInfo+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, CMOS_640K
    jz Check512K
    es
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], $0A
    jnz ReadIt
    jmps GoAboveMegabyte
    nop
    ;; Also: NEXT_A1 (PCAT84)
    Check512K:
    es
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], 8
    jnz ReadIt
    ;; Also: NEXT_A2 (PCAT86)
    GoAboveMegabyte:
    es
    mov byte [DS_SELECTOR+DescriptorBaseHigh], $10
    mov al, ADAPTER_PARITY_ERROR
    out DmaPage0, al
    ;; Also: NEXT_A (PCAT86)
    ReadIt:
    es
    mov al, [DS_SELECTOR+DescriptorBaseHigh]
    out SpareBank, al
    es
    cmp byte [DS_SELECTOR+DescriptorBaseHigh], $FE
    jnz ReadWord
    jmps Done
    nop
    ;; Also: NEXT_B (PCAT84)
    ReadWord:
    mov ax, DS_SELECTOR
    mov ds, ax
    sub di, di
    mov ax, [di]
    mov dx, ax
    mov si, di                          ; offset 0, for a message
    sub ax, ax
    mov [di], ax                        ; changes the first word, for the parity
    sub cx, cx
    ;; Also: Z2 (PCAT86)
    Wait:
    loop Wait                           ; a quarter of a second, for memory that has lost its refresh to forget
    pop cx
    pop ax
    push ax
    push cx
    cmp ax, dx                          ; the kilobytes below this block
    mov ax, dx                          ; what was read, for a message
    jnz KeepMemoryError
    pop cx
    pop ax
    add ax, 64
    push ax
    push cx
    push ax

    ; Show the kilobytes again.
    mov bx, 10
    mov cx, 5
    sub di, di
    ;; Also: DEC_LOOP (PCAT84)
    NextDigit:
    xor dx, dx
    div bx
    or dl, $30
    push dx
    loop NextDigit
    mov cx, 5
    ;; Also: PRT_DEC (PCAT86)
    ShowDigit:
    pop ax
    call PrintProtected
    inc di
    loop ShowDigit
    mov cx, 6
    mov si, KbOkText-ROM_BASE
    ;; Also: KB_LOOP_1 (PCAT84)
    ShowText:
    cs
    mov al, [si]
    inc si
    call PrintProtected
    inc di
    loop ShowText
    pop ax
    pop cx
    pop ax
    loop GoOn

    ; A parity error that is no block's comes up only here.
    out $89, al
    xchg al, ah
    out $8A, al
    in al, BoardControl
    and al, PARITY_ERRORS
    xchg al, ah
    in al, DmaPage0
    and ah, al
    in al, $8A
    xchg al, ah
    in al, $89
    jnz KeepMemoryError
    jmps Done
    nop
    ;; Also: KB_LOOP_2 (PCAT84)
    GoOn:
    push ax
    push cx
    jmp NextBlock
    ;; Also: KB_LOOP_3 (PCAT86)
    Done:
    mov al, $34
    out Checkpoint, al
    jmp ResetProcessor
.endproc

;; Keeps what is wrong with the memory in page registers, takes the size to be what was good, and resets the 80286.
;; <Checkpoint> says which test it was.
;; In: AX = the bits that were wrong, or the word that was, SI = the offset, the stack = the pass's three words
;; Also: E21A (PCAT86)
.proc KeepMemoryError
    ; Keep the bits that were wrong, and where, for <ReportMemoryError>: BL to page register 1, BH to 2, and the
    ; address to 3 to 5.
    out DmaPage3, al
    mov al, ah
    jmps *+2
    out DmaPage1, al
    mov ax, si
    out SpareOffset, al
    xchg ah, al
    jmps *+2
    out SpareOffsetHigh, al
    sub si, si
    stosw                               ; clears the address's segment's first word, for its parity

    ; Forget a parity error.
    in al, BoardControl
    or al, PARITY_CHECKS_OFF
    jmps *+2
    out BoardControl, al
    and al, PARITY_CHECKS_ON
    jmps *+2
    out BoardControl, al
    mov ax, DATA_SELECTOR
    mov ds, ax
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    mov bl, al
    mov al, CmosMemoryInfo+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    mov bh, al
    pop cx
    pop ax                              ; the blocks that were left
    mov cx, ax                          ; the blocks that are good
    cmp ax, 512
    jb KeepBase
    cmp ax, 640
    jb Above512K
    test bh, CMOS_640K
    jnz From640K
    sub ax, 512
    jmps KeepAdded
    nop
    From640K:
    sub ax, 640
    jmps KeepAdded
    nop
    ;; Also: M1 (PCAT86)
    Above512K:
    test bh, CMOS_640K
    jnz KeepBase
    sub ax, 512
    ;; Also: M2 (PCAT86)
    KeepAdded:
    mov cx, ax
    mov al, CmosFoundMemoryHigh+NMI_OFF
    out CmosAddress, al
    mov al, ch
    jmps *+2
    out CmosData, al
    mov al, CmosFoundMemory+NMI_OFF
    jmps *+2
    out CmosAddress, al
    mov al, cl
    jmps *+2
    out CmosData, al
    jmps HaveCounts
    nop
    ;; Also: M3 (PCAT86)
    KeepBase:
    mov [MemorySize], ax
    HaveCounts:
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    mov al, 3                           ; after the reset, go on at <ReportMemoryError>
    jmps *+2
    out CmosData, al
    jmp ResetProcessor
.endproc

;; Shutdown 3: shows where the memory is bad and the bits that were, as `aaaaaa bbbb 20x`. The message is error 203 when
;; two blocks are one memory, 202 when a block's own address lines failed, and 201 otherwise. Messages about parity
;; errors follow.
;; Also: SHUT3 (PCAT86)
.proc ReportMemoryError
    mov ax, BIOS_DATA
    mov ds, ax

    ; Show a new line, the address, a space, and the wrong bits.
    mov byte [FactoryErrors+1], 0
    or byte [FactoryErrors+1], FAULT_MEMORY
    mov al, 13
    call PrintCharacter
    mov al, 10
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
    nop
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
    mov cx, $000E                       ; the page registers that had the memory's error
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
    cmp byte [RestartFlag], KEYBOARD_WELL ; it said so in <ChooseDisplay>
    jz TestClock

    ; Give the keyboard time to take its last byte.
    mov al, KEYBOARD_ON
    call SendToController
    mov bh, 4
    ;; Also: LOOP1 (PCAT86)
    WaitForFirst:
    call WaitForController
    jnz TestClock
    dec bh
    jnz WaitForFirst

    ; With the keyboard's line held, its clock must be low.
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
    nop

    ; The keyboard's own test, which ends with $AA.
    ;; Also: G11 (PCAT86)
    ResetIt:
    call ResetKeyboard
    jcxz NoAnswer
    mov al, $37
    out Checkpoint, al
    cmp bl, $AA
    jne NoAnswer
    mov al, $38
    out Checkpoint, al
    mov al, KEYBOARD_ON
    call SendToController
    sub cx, cx                          ; no other byte may come
    Wait:
    loop Wait
    in al, KeyboardController
    test al, OUTPUT_FULL
    je StartVectors
    mov al, $39
    out Checkpoint, al
    in al, KeyboardData                 ; the stuck key's code
    call PrintByte
    jmps KeyboardError
    nop

    ; Without the right answer from the keyboard, have the controller test the lines to it, to tell which of them
    ; failed.
    NoAnswer:
    cli
    mov al, TEST_KEYBOARD_LINES         ; has the controller test the keyboard's lines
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
    nop
    HaveResult:
    in al, KeyboardData
    cmp al, 0
    jz KeyboardError
    or byte [FactoryErrors+1], FAULT_KEYBOARD_OR_SYSTEM ; it says what is wrong with the lines
    mov si, Error303Text-ROM_BASE
    jmps Show
    nop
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

    ; The vectors again, as the tests used interrupts.
    mov al, $FF
    out InterruptMask, al
    cli
    mov al, $60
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

    ; Vectors $60 to $67 are for programs, which find 0 there.
    mov di, $60*4                       ; the vectors for programs, $60 to $67, are 0
    mov cx, 14
    ;; Also: F7A2 (PCAT86)
    ClearVector:
    mov word [di], 0
    add di, 2
    loop ClearVector
    test byte [$0412], NO_FACTORY_JUMPER
    jnz ResetDisk
    mov word [TimerVector], BlinkInterrupt-ROM_BASE ; the factory's machine blinks at each tick
    mov al, $FE
    out InterruptMask, al
    ResetDisk:
    sti
    call SetDataSegment

    ; On a warm start the fixed disk's controller may be at work.
    cmp word [RestartFlag], $1234
    jnz TestDiskette
    mov cx, $00FF
    mov dx, DiskControl
    mov al, 4                           ; resets the fixed disk's controller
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
    mov dx, DisketteRate                ; the slowest data rate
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

    ; Reset the first diskette drive, and move its head to tracks 1 and 34.
    mov dl, ah
    int $13
    test ah, $FF
    jnz DisketteError
    mov dx, DisketteControl
    mov al, $1C                         ; drive 0's motor on
    out dx, al
    sub cx, cx                          ; a second
    mov dl, 12
    WaitForSpeed:
    loop WaitForSpeed                   ; a second for the motor
    dec dl
    jnz WaitForSpeed
    xor dx, dx
    mov ch, 1
    mov [DrivesAtHome], dl              ; the head's place isn't known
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
    mov al, $0C                         ; the motor off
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
    ; What the settings say of themselves.
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    and al, $E0
    jz TestClock
    test al, $80
    mov si, Error161Text-ROM_BASE
    jz BadSettings
    call ShowError
    jmps ReportDisplay
    nop
    ;; Also: B2_OK (PCAT84)
    BadSettings:
    mov si, Error162Text-ROM_BASE
    call ShowError
    jmps ReportDisplay
    nop

    ; The clock must have an update, and end it.
    ;; Also: C_OK (PCAT86)
    TestClock:
    mov bl, 3
    ;; Also: D_OK (PCAT86)
    WaitAgain:
    sub cx, cx
    ;; Also: E_OK (PCAT86)
    WaitForUpdate:
    mov al, ClockStatusA+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $80
    jnz UpdateBegan
    loop WaitForUpdate
    dec bl
    jnz WaitAgain
    ;; Also: F_OK (PCAT86)
    ClockError:
    mov si, Error163Text-ROM_BASE
    call ShowError
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    in al, CmosData
    or al, CMOS_BAD_TIME
    xchg al, ah
    out CmosAddress, al
    xchg al, ah
    jmps *+2
    out CmosData, al
    jmps CheckMemorySize
    nop
    ;; Also: G_OK (PCAT86)
    UpdateBegan:
    mov cx, 600
    ;; Also: I_OK (PCAT86)
    WaitForEnd:
    mov al, ClockStatusA+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $80
    loopne WaitForEnd
    jcxz ClockError

    ; The memory's size, and the display.
    ;; Also: H_OK (PCAT86)
    CheckMemorySize:
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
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
;; controller keep $55 and $AA, too. An adapter that is there and fails is error 601.
;; Also: J_OK (PCAT86)
.proc TestDiskAdapter
    ; See whether the adapter has fixed disks too: its registers keep what is written.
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
    and al, $0C                         ; neither data nor an error of the disk is waiting
    jz Found
    jmps StartDisks
    nop
    ;; Also: J_OK2 (PCAT86)
    TestRegister:
    mov dx, DiskCylinder
    mov al, $55
    out dx, al
    jmps *+2
    in al, dx
    cmp al, $55
    jnz StartDisks
    mov al, $AA
    out dx, al
    jmps *+2
    in al, dx
    cmp al, $AA
    jnz StartDisks
    ;; Also: J_OK3 (PCAT86)
    Found:
    mov byte [DriveKinds], COMBINED_ADAPTER
    mov al, $3D
    out Checkpoint, al
    call SetUpDiskettes
    call SetDataSegment
    cmp byte [DriveStates+1], 0
    jz StartDisks
    or byte [Equipment], $40
    ; Falls into <StartDisks>.
.endproc

;; Compares the second diskette drive with the settings, and sets up the fixed disks if the settings have any.
;; In: AH = $FF when there is a second diskette drive, or 0
;; Also: F15C (PCAT86)
.proc StartDisks
    mov al, $3E
    out Checkpoint, al
    mov al, CmosDiagnostics+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    test al, $C0
    jnz StartRoms
    mov al, CmosDisks+NMI_OFF
    out CmosAddress, al
    jmps *+2
    in al, CmosData
    cmp al, 0
    jz StartRoms
    call SetUpDisks                     ; a type isn't 0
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

    ; Look for ROMs on the adapters, each 2K from $C8000 to $E0000.
    sub al, al
    out $D2, al                         ; the refresh takes the bus for the whole address
    jmps *+2
    out SecondDmaMask, al
    mov dx, $C800
    ;; Also: ROM_SCAN2 (PCAT86)
    NextRom:
    mov ds, dx
    sub bx, bx
    mov ax, [bx]
    push bx                             ; gives the bus time
    pop bx
    cmp ax, $AA55
    jnz Skip
    call StartRom
    jmps IsLast
    nop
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
    nop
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
    ; Find the printers' ports, and the serial adapters'.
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
    test al, $F8                        ; an 8250 has zeros there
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
    ror al, cl                          ; the number of printers to bits 14 and 15 of <Equipment>
    or al, bl                           ; twice the serial adapters, in bits 1 to 3
    mov [Equipment+1], al
    ; Falls into <StartKeyboard>.
.endproc

;; Clears the state of the keys, and lets the keyboard interrupt.
;; Also: K_OK (PCAT84)
.proc StartKeyboard
    sub ax, ax
    mov [ShiftState], ax
    in al, InterruptMask
    and al, $FD
    jmps *+2
    out InterruptMask, al

    ; Ask the keyboard what it is, for <KeyboardInterrupt> to read.
    mov byte [FactoryErrors], 0         ; no more errors than what BP says

    ; Without errors go on. Otherwise beep twice, and wait for F1.
    cmp bp, 0
    je EndTests
    cmp byte [RestartFlag], $64
    jnz WaitForF1
    mov byte [FactoryErrors], $AA       ; tells the factory's device that something failed
    jmps EndTests
    nop
.endproc

;; Beeps, and waits for F1 after an error.
;; In: DL = the short beeps, BP = which messages there were
;; Also: ERR_WAIT (PCAT86)
.proc WaitForF1
    mov dx, 2
    call ErrorBeeps
    in al, KeyboardController
    and al, CONTROLLER_UNLOCKED
    mov si, ResumeText-ROM_BASE
    jnz ShowResume
    mov si, UnlockText-ROM_BASE
    call PrintMessage
    mov si, ResumeText-ROM_BASE
    ;; Also: ERR_WAIT2 (PCAT86)
    ShowResume:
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
    sub ah, ah                          ; the screen empty again
    mov al, [DisplayMode]
    int $10

    ; The tables of the protected mode's tests were in the user's memory.
    mov cx, 500                         ; words: the tables of descriptors that were at <TestIdt>
    mov di, TestIdt
    sub ax, ax
    mov es, ax
    ;; Also: F20_A (PCAT86)
    ClearNext:
    es
    mov [di], ax
    add di, 2
    loop ClearNext
    call SetTimeOfDay                   ; the time of day
    mov ax, STARTUP_STACK
    mov ss, ax
    mov sp, STARTUP_STACK_TOP
    mov al, $40
    out Checkpoint, al

    ; Look for an 80287, whose control and status words must be what FNINIT makes them.
    mov ax, [FarPointer]
    push ax
    sub ax, ax
    mov [FarPointer], ax
    esc 28, bx                          ; FNINIT
    xor ax, ax
    esc 15, [FarPointer]                ; FNSTCW
    pusha                               ; time to write it
    popa
    and word [FarPointer], $1F3F
    cmp word [FarPointer], $033F
    jnz CompareSettings
    wait
    esc 47, [FarPointer]                ; FNSTSW
    pusha
    popa
    test word [FarPointer], $B8BF
    jnz CompareSettings
    in al, SecondInterruptMask
    and al, $DF                         ; its interrupt on: IRQ 13
    jmps *+2
    out SecondInterruptMask, al
    in al, InterruptMask                ; the second controller's interrupts may come
    and al, $FB
    jmps *+2
    out InterruptMask, al
    or byte [Equipment], 2
    ;; Also: NO_287 (PCAT86)
    CompareSettings:
    pop ax
    mov [FarPointer], ax
    cmp byte [RestartFlag], $64
    jnz LastRom
    jmps StartSystem
    nop
    ;; Also: END_287 (PCAT86)
    LastRom:
    in al, SecondInterruptMask          ; IRQ 9 on, which is an adapter's IRQ 2
    and al, $FD
    jmps *+2
    out SecondInterruptMask, al
    mov al, $41
    out Checkpoint, al
    mov al, $AD                         ; so that the clock's address isn't left at a byte that matters
    out CmosAddress, al
    mov byte [RestartFlag], 0

    ; A ROM on the board at $E0000 has 64K.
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
    jmps *+2
    out BoardControl, al
    and al, PARITY_CHECKS_ON
    jmps *+2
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
    mov al, $2D
    out CmosAddress, al
    in al, BoardControl
    jmps *+2
    and al, PARITY_CHECKS_ON
    out BoardControl, al
    mov word [FarPointer], 3            ; its offset 3
    mov [FarPointerSegment], es
    mov al, $42
    out Checkpoint, al
    callf [FarPointer]
    ; Falls into <StartSystem>.
.endproc

;; Shutdown 4: starts the system from a disk.
;; Also: SHUT4 (PCAT86)
.proc StartSystem
    mov al, $2D
    out CmosAddress, al
    in al, BoardControl
    jmps *+2
    and al, PARITY_CHECKS_ON
    out BoardControl, al
    mov al, $43
    out Checkpoint, al
    int $19                             ; <BootServices>
.endproc
