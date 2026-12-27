; retrocore: style=strict

;; The tests of the 80286's protected mode in an IBM PC AT.

.if VERSION >= 2

;; Tests the instructions that protected mode has, and the checks that it makes. An interrupt's gate is ready for each
;; of the 32 exceptions; those of the tests go to <TestException>, which has the number to expect in a page register,
;; and clears it when it comes.
;; Also: POST3 (PCAT86)
.proc TestProtectedMode
    call SetDataSegment
    mov al, $F0
    out Checkpoint, al
    mov ax, 7*HIGH+CmosShutdown+NMI_OFF ; after the reset, go on at <ReportProtectedError>, unless all goes well
    call WriteCmos
    mov sp, TEST_STACK
    mov ss, sp
    mov sp, TEST_STACK_TOP
    call EnterTestMode
    mov ax, GDT_SELECTOR
    mov es, ax
    mov ds, ax

    ; A stack at 0.
    es
    mov word [SS_SELECTOR+DescriptorBase], 0
    es
    mov byte [SS_SELECTOR+DescriptorBaseHigh], 0
    mov si, SS_SELECTOR
    mov ss, si
    mov sp, SEGMENT_64K-2
    smsw ax
    test ax, PROTECTED_MODE
    jnz TestSoftwareInterrupt
    jmp EndProtectedTests
    TestSoftwareInterrupt:
    mov al, $F1
    out Checkpoint, al
    mov al, $B0                         ; interrupt 32 is expected
    out $8B, al
    int 32                              ; through the first gate after the exceptions'
    sub cx, cx
    ;; Also: LOOP1 (PCAT86)
    WaitForInterrupt:
    in al, $8B
    and al, al
    loopne WaitForInterrupt
    jz TestSegmentLimit                 ; 0 when it came
    jmp EndProtectedTests
    TestSegmentLimit:
    mov al, $F2
    out Checkpoint, al
    mov al, $9D                         ; exception 13, of a wrong access
    out $8B, al
    mov word [ES_SELECTOR+DescriptorLimit], 0 ; a segment of one byte
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 1
    mov word [ES_SELECTOR+DescriptorBase], 0
    push 72
    pop es
    sub di, di
    es
    mov ax, [di]                        ; a word is more than that
    sub cx, cx
    ;; Also: LOOP2 (PCAT86)
    WaitForProtection:
    in al, $8B
    and al, al
    loopne WaitForProtection
    jz TestTaskRegisters
    jmp EndProtectedTests
    TestTaskRegisters:
    mov al, $F3
    out Checkpoint, al

    ; The registers for the task's table and for its state.
    mov di, LOCAL_TABLE_SELECTOR
    lldt di
    sub ax, ax
    sldt ax
    and ax, $00F8
    cmp ax, LOCAL_TABLE_SELECTOR
    jnz Fail
    mov di, TASK_SELECTOR
    ltr di
    sub ax, ax
    str ax
    and ax, $00F8
    cmp ax, TASK_SELECTOR
    jnz Fail

    ; The flag for the direction, both ways, and the one for interrupts, which are off.
    std
    pushf
    pop ax
    test ax, $0200
    jz TestDirection
    ;; Also: ERROR (PCAT86)
    Fail:
    jmp EndProtectedTests
    TestDirection:
    test ax, $0400
    jnz TestDirectionClear
    jmp EndProtectedTests
    TestDirectionClear:
    cld
    pushf
    pop ax
    test ax, $0400
    jz TestBound
    jmp EndProtectedTests
    TestBound:
    mov al, $F4
    out Checkpoint, al
    push 72
    pop es
    sub di, di
    es                                  ; the limits: 0 and $7FFF
    mov word [di], 0
    es
    mov word [di+2], $7FFF
    mov al, $95                         ; exception 5, which must not come yet
    out $8B, al
    mov ax, $1000
    es                                  ; $1000 is within the limits
    bound ax, [di]
    sub cx, cx
    ;; Also: LOOPA (PCAT86)
    WaitForBound:
    loop WaitForBound
    in al, $8B
    cmp al, 0                           ; still there: it didn't come
    jnz TestBoundBelow
    jmp EndProtectedTests
    TestBoundBelow:
    sub di, di
    es                                  ; the lower limit $3FF0 now
    mov word [di], $3FF0
    mov ax, $1000
    es
    bound ax, [di]
    sub cx, cx
    ;; Also: LOOPB (PCAT86)
    WaitForSecond:
    in al, $8B
    cmp al, 0
    loopne WaitForSecond
    jz TestBoundAbove                   ; it came
    jmp EndProtectedTests
    TestBoundAbove:
    mov al, $95
    out $8B, al
    sub di, di
    es
    mov word [di], 0
    es
    mov word [di+2], $0FFF              ; and now the upper one $0FFF
    mov ax, $1000
    es
    bound ax, [di]
    sub cx, cx
    ;; Also: LOOPC (PCAT86)
    WaitForThird:
    in al, $8B
    cmp al, 0
    loopne WaitForThird
    jz TestRegisterCopies
    jmp EndProtectedTests
    TestRegisterCopies:
    mov al, $F5
    out Checkpoint, al

    ; Seven registers with 1 to 7, through PUSHA and POPA.
    mov ax, 1
    mov bx, ax
    inc bx
    mov cx, bx
    inc cx
    mov dx, cx
    inc dx
    mov di, dx
    inc di
    mov si, di
    inc si
    push bp
    mov bp, si
    inc bp
    pusha
    sub ax, ax
    mov bx, ax
    mov cx, ax
    mov dx, ax
    mov di, ax
    mov si, ax
    mov bp, ax
    popa
    cmp bp, 7                           ; it tests all of them but SP
    pop bp
    jnz Fail1
    cmp ax, 1
    jnz Fail1
    cmp bx, 2
    jnz Fail1
    cmp cx, 3
    jnz Fail1
    cmp dx, 4
    jnz Fail1
    cmp di, 5
    jnz Fail1
    cmp si, 6
    jz TestVerify
    ;; Also: ERROR_EXIT1 (PCAT86)
    Fail1:
    jmp EndProtectedTests
    TestVerify:
    mov al, $F6
    out Checkpoint, al

    ; A segment at $F000 that may be written, and then one that may only be read.
    mov word [ES_SELECTOR+DescriptorLimit], SEGMENT_64K
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 0
    mov word [ES_SELECTOR+DescriptorBase], $F000
    mov ax, ES_SELECTOR
    mov es, ax
    ds
    verw ax
    jnz Fail1                           ; zero = it may be written
    mov byte [ES_SELECTOR+DescriptorAccess], $91
    mov ax, ES_SELECTOR
    mov es, ax
    ds
    verw ax
    jz Fail1
    mov ax, ES_SELECTOR
    ds
    verr ax
    jnz Fail1
    mov al, $9D
    out $8B, al
    sub si, si
    es                                  ; the write is exception 13
    mov byte [si], 0
    sub cx, cx
    ;; Also: LOOPD (PCAT86)
    WaitForWrite:
    in al, $8B
    and al, al
    loopne WaitForWrite
    jnz Fail1
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov al, $F7
    out Checkpoint, al

    ; ARPL gives a selector at most the privilege of another one, and tells with the zero flag if it changed it.
    mov ax, ES_SELECTOR
    mov bx, DS_SELECTOR
    or ax, 3                            ; the lowest privilege
    arpl bx, ax
    jnz Fail1
    and bl, 3
    cmp bl, 3
    jnz Fail1
    mov bx, DS_SELECTOR
    mov ax, ES_SELECTOR
    or bl, 3
    arpl bx, ax
    jz Fail1
    and bl, 3
    cmp bl, 3
    jnz Fail2
    mov al, $F8
    out Checkpoint, al

    ; LAR gives a segment's access.
    mov byte [ES_SELECTOR+DescriptorAccess], USER_DATA_ACCESS
    mov bx, ES_SELECTOR
    sub ax, ax
    lar ax, bx
    jnz Fail2
    cmp ah, USER_DATA_ACCESS
    jnz Fail2
    mov al, $F9
    out Checkpoint, al

    ; LSL gives a segment's limit.
    mov word [ES_SELECTOR+DescriptorLimit], $AAAA
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov ax, ES_SELECTOR
    lsl bx, ax
    jz CheckLimit
    ;; Also: ERROR_EXIT2 (PCAT86)
    Fail2:
    jmp EndProtectedTests
    CheckLimit:
    cmp bx, $AAAA
    mov word [ES_SELECTOR+DescriptorLimit], $5555
    mov ax, ES_SELECTOR
    lsl bx, ax
    jnz Fail2
    cmp bx, $5555
    jnz Fail2
    mov al, $FA
    out Checkpoint, al

    ; Write to memory at $1B0000, $1B8000 and $1A0000. The displays' memory at $B0000, $B8000 and $A0000 must not have
    ; it.
    push 8
    pop ds
    mov word [ES_SELECTOR+DescriptorLimit], SEGMENT_64K
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $1B
    mov word [ES_SELECTOR+DescriptorBase], 0
    push 72
    pop es
    sub di, di
    es
    mov word [di], $AA55
    mov word [ES_SELECTOR+DescriptorBase], $8000
    push 72
    pop es
    es
    mov word [di], $AA55
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $1A
    mov word [ES_SELECTOR+DescriptorBase], 0
    push 72
    pop es
    es
    mov word [di], $AA55
    push 32
    pop ds
    mov ax, [di]
    push 40
    pop ds
    mov bx, [di]
    push 48
    pop ds
    mov cx, [di]
    push ax
    mov al, $35                         ; for <ReportProtectedError>: error 109
    out Checkpoint, al
    pop ax
    cmp ax, $AA55
    jz EndProtectedTests
    cmp bx, $AA55
    jz EndProtectedTests
    cmp cx, $AA55
    jz EndProtectedTests
    mov al, $34
    out Checkpoint, al
    ; Falls into <PassProtectedTests>.
.endproc
.endif

.if VERSION = 1

;; Tests the instructions that protected mode has, and the checks that it makes. An interrupt's gate is ready for each
;; of the 32 exceptions; those of the tests go to <TestException>, which has the number to expect in a page register,
;; and clears it when it comes.
;; Also: POST7 (PCAT84)
.proc TestProtectedMode
    call SetDataSegment
    mov al, $F0
    out Checkpoint, al
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    mov al, 7
    jmps *+2
    out CmosData, al
    mov sp, TEST_STACK
    mov ss, sp
    mov sp, TEST_STACK_TOP
    call EnterTestMode
    mov ax, GDT_SELECTOR
    mov es, ax
    mov ds, ax

    ; A stack at 0.
    es
    mov word [SS_SELECTOR+DescriptorBase], 0
    es
    mov byte [SS_SELECTOR+DescriptorBaseHigh], 0
    mov si, SS_SELECTOR
    mov ss, si
    mov sp, SEGMENT_64K-2
    smsw ax
    test ax, PROTECTED_MODE
    jnz TestSoftwareInterrupt
    jmp EndProtectedTests
    TestSoftwareInterrupt:
    mov al, $F1
    out Checkpoint, al
    mov al, $AF
    out $8B, al
    int 32                              ; through the first gate after the exceptions'
    sub cx, cx
    ;; Also: LOOP1 (PCAT86)
    WaitForInterrupt:
    in al, $8B
    and al, al
    loopne WaitForInterrupt
    jz TestSegmentLimit                 ; 0 when it came
    jmp EndProtectedTests
    TestSegmentLimit:
    mov al, $F2
    out Checkpoint, al
    mov al, $9D                         ; exception 13, of a wrong access
    out $8B, al
    mov word [ES_SELECTOR+DescriptorLimit], 0 ; a segment of one byte
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 1
    mov word [ES_SELECTOR+DescriptorBase], 0
    mov ax, ES_SELECTOR
    mov es, ax
    sub di, di
    es
    mov ax, [di]                        ; a word is more than that
    sub cx, cx
    ;; Also: LOOP2 (PCAT86)
    WaitForProtection:
    in al, $8B
    and al, al
    loopne WaitForProtection
    jz TestTaskRegisters
    jmp EndProtectedTests
    TestTaskRegisters:
    mov al, $F3
    out Checkpoint, al

    ; The registers for the task's table and for its state.
    mov di, LOCAL_TABLE_SELECTOR
    lldt di
    sub ax, ax
    sldt ax
    and ax, $00F8
    cmp ax, LOCAL_TABLE_SELECTOR
    jnz Fail
    mov di, TASK_SELECTOR
    ltr di
    sub ax, ax
    str ax
    and ax, $00F8
    cmp ax, TASK_SELECTOR
    jnz Fail

    ; The flag for the direction, both ways, and the one for interrupts, which are off.
    std
    pushf
    pop ax
    test ax, $0200
    jz TestDirection
    ;; Also: ERROR (PCAT86)
    Fail:
    jmp EndProtectedTests
    TestDirection:
    test ax, $0400
    jnz TestDirectionClear
    jmp EndProtectedTests
    TestDirectionClear:
    cld
    pushf
    pop ax
    test ax, $0400
    jz TestBound
    jmp EndProtectedTests
    TestBound:
    mov al, $F4
    out Checkpoint, al
    mov ax, ES_SELECTOR
    mov es, ax
    sub di, di
    es                                  ; the limits: 0 and $7FFF
    mov word [di], 0
    es
    mov word [di+2], $7FFF
    mov al, $95                         ; exception 5, which must not come yet
    out $8B, al
    mov ax, $1000
    es                                  ; $1000 is within the limits
    bound ax, [di]
    sub cx, cx
    ;; Also: LOOPA (PCAT86)
    WaitForBound:
    loop WaitForBound
    in al, $8B
    cmp al, 0                           ; still there: it didn't come
    jnz TestBoundBelow
    jmp EndProtectedTests
    TestBoundBelow:
    sub di, di
    es                                  ; the lower limit $3FF0 now
    mov word [di], $3FF0
    mov ax, $1000
    es
    bound ax, [di]
    sub cx, cx
    ;; Also: LOOPB (PCAT86)
    WaitForSecond:
    in al, $8B
    cmp al, 0
    loopne WaitForSecond
    jz TestBoundAbove                   ; it came
    jmp EndProtectedTests
    TestBoundAbove:
    mov al, $95
    out $8B, al
    sub di, di
    es
    mov word [di], 0
    es
    mov word [di+2], $0FFF              ; and now the upper one $0FFF
    mov ax, $1000
    es
    bound ax, [di]
    sub cx, cx
    ;; Also: LOOPC (PCAT86)
    WaitForThird:
    in al, $8B
    cmp al, 0
    loopne WaitForThird
    jz TestRegisterCopies
    jmp EndProtectedTests
    TestRegisterCopies:
    mov al, $F5
    out Checkpoint, al

    ; Seven registers with 1 to 7, through PUSHA and POPA.
    mov ax, 1
    mov bx, ax
    inc bx
    mov cx, bx
    inc cx
    mov dx, cx
    inc dx
    mov di, dx
    inc di
    mov si, di
    inc si
    push bp
    mov bp, si
    inc bp
    pusha
    sub ax, ax
    mov bx, ax
    mov cx, ax
    mov dx, ax
    mov di, ax
    mov si, ax
    mov bp, ax
    popa
    cmp bp, 7                           ; it tests all of them but SP
    pop bp
    jnz Fail1
    cmp ax, 1
    jnz Fail1
    cmp bx, 2
    jnz Fail1
    cmp cx, 3
    jnz Fail1
    cmp dx, 4
    jnz Fail1
    cmp di, 5
    jnz Fail1
    cmp si, 6
    jnz Fail1
    jmps TestVerify
    nop
    ;; Also: ERROR_EXIT1 (PCAT86)
    Fail1:
    jmp EndProtectedTests
    TestVerify:
    mov al, $F6
    out Checkpoint, al

    ; A segment at $F000 that may be written, and then one that may only be read.
    mov word [ES_SELECTOR+DescriptorLimit], SEGMENT_64K
    mov byte [ES_SELECTOR+DescriptorBaseHigh], 0
    mov word [ES_SELECTOR+DescriptorBase], $F000
    mov ax, ES_SELECTOR
    mov es, ax
    ds
    verw ax
    jnz Fail1                           ; zero = it may be written
    mov byte [ES_SELECTOR+DescriptorAccess], $91
    mov ax, ES_SELECTOR
    mov es, ax
    ds
    verw ax
    jz Fail1
    mov ax, ES_SELECTOR
    ds
    verr ax
    jnz Fail1
    mov al, $9D
    out $8B, al
    sub si, si
    es                                  ; the write is exception 13
    mov byte [si], 0
    sub cx, cx
    ;; Also: LOOPD (PCAT86)
    WaitForWrite:
    in al, $8B
    and al, al
    loopne WaitForWrite
    jnz Fail1
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov al, $F7
    out Checkpoint, al

    ; ARPL gives a selector at most the privilege of another one, and tells with the zero flag if it changed it.
    mov ax, ES_SELECTOR
    mov bx, DS_SELECTOR
    or ax, 3                            ; the lowest privilege
    arpl bx, ax
    jnz Fail1
    and bl, 3
    cmp bl, 3
    jnz Fail1
    mov bx, DS_SELECTOR
    mov ax, ES_SELECTOR
    or bl, 3
    arpl bx, ax
    jz Fail1
    and bl, 3
    cmp bl, 3
    jnz Fail2
    mov al, $F8
    out Checkpoint, al

    ; LAR gives a segment's access.
    mov byte [ES_SELECTOR+DescriptorAccess], USER_DATA_ACCESS
    mov bx, ES_SELECTOR
    sub ax, ax
    lar ax, bx
    jnz Fail2
    cmp ah, USER_DATA_ACCESS
    jnz Fail2
    mov al, $F9
    out Checkpoint, al

    ; LSL gives a segment's limit.
    mov word [ES_SELECTOR+DescriptorLimit], $AAAA
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov ax, ES_SELECTOR
    lsl bx, ax
    jz CheckLimit
    ;; Also: ERROR_EXIT2 (PCAT86)
    Fail2:
    jmp EndProtectedTests
    CheckLimit:
    cmp bx, $AAAA
    mov word [ES_SELECTOR+DescriptorLimit], $5555
    mov ax, ES_SELECTOR
    lsl bx, ax
    jnz Fail2
    cmp bx, $5555
    jnz Fail2
    mov al, $FA
    out Checkpoint, al
    mov ax, GDT_SELECTOR
    mov ds, ax
    mov word [ES_SELECTOR+DescriptorLimit], SEGMENT_64K
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $1B
    mov word [ES_SELECTOR+DescriptorBase], 0
    mov ax, ES_SELECTOR
    mov es, ax
    sub di, di
    es
    mov word [di], $AA55
    mov word [ES_SELECTOR+DescriptorBase], $8000
    mov ax, ES_SELECTOR
    mov es, ax
    es
    mov word [di], $AA55
    mov byte [ES_SELECTOR+DescriptorBaseHigh], $1A
    mov word [ES_SELECTOR+DescriptorBase], 0
    mov ax, ES_SELECTOR
    mov es, ax
    es
    mov word [di], $AA55
    mov bx, MONOCHROME_SELECTOR
    mov ds, bx
    mov ax, [di]
    mov bx, COLOR_SELECTOR
    mov ds, bx
    mov bx, [di]
    mov cx, ENHANCED_SELECTOR
    mov ds, cx
    mov cx, [di]
    push ax
    mov al, $35                         ; for <ReportProtectedError>: error 109
    out Checkpoint, al
    pop ax
    cmp ax, $AA55
    jz EndProtectedTests
    cmp bx, $AA55
    jz EndProtectedTests
    cmp cx, $AA55
    jz EndProtectedTests
    mov al, $34
    out Checkpoint, al
    ; Falls into <PassProtectedTests>.
.endproc
.endif

;; All went well: go on at <ClearCheckResults>.
;; Also: NORMAL_EXIT (PCAT86)
.proc PassProtectedTests
.if VERSION >= 2
    mov ax, 6*HIGH+CmosShutdown+NMI_OFF
    call WriteCmos
.else
    mov al, CmosShutdown+NMI_OFF
    out CmosAddress, al
    mov al, 6
    jmps *+2
    out CmosData, al
.endif
; Falls into <EndProtectedTests>.
.endproc

;; Resets the 80286, which goes on where <CmosShutdown> says.
;; Also: ERROR_EXIT (PCAT86)
.proc EndProtectedTests
    jmp ResetProcessor
.endproc
