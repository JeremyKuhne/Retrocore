; retrocore: style=strict

;; The interrupts of the 80286's protected mode in the tests of an IBM PC AT. Each has a number, which it writes to
;; <Checkpoint>.

;; Interrupt 0 and the ones up to 31 are the 80286's own. Those that it doesn't make have a gate too. This is a division
;; by 0.
;; Also: EXC_00 (PCAT86)
.proc Exception0
    mov al, $90
    jmp TestException
.endproc

;; Exception 1: a single step.
;; Also: EXC_01 (PCAT86)
.proc Exception1
    mov al, $91
    jmp TestException
.endproc

;; Exception 2: the one that can't be masked.
;; Also: EXC_02 (PCAT86)
.proc Exception2
    mov al, $92
    jmp TestException
.endproc

;; Exception 3: a breakpoint.
;; Also: EXC_03 (PCAT86)
.proc Exception3
    mov al, $93
    jmp TestException
.endproc

;; Exception 4: an overflow.
;; Also: EXC_04 (PCAT86)
.proc Exception4
    mov al, $94
    jmp TestException
.endproc

;; Exception 5: a BOUND outside its limits. The BOUND runs again after it, so this gives it the limits 0 and $7FFF.
;; Also: EXC_05 (PCAT86)
.proc Exception5
    push es
.if VERSION >= 2
    push 72
    pop es
.else
    mov ax, ES_SELECTOR
    mov es, ax
.endif
    sub di, di
    es
    mov word [di], 0
    es
    mov word [di+2], $7FFF
    pop es
    mov al, $95
    jmp TestException
.endproc

;; Exception 6: no such instruction.
;; Also: EXC_06 (PCAT86)
.proc Exception6
    mov al, $96
.if VERSION >= 2
    jmps TestException
.else
    jmp TestException
.endif
.endproc

;; Exception 7: no coprocessor.
;; Also: EXC_07 (PCAT86)
.proc Exception7
    mov al, $97
.if VERSION >= 2
    jmps TestException
.else
    jmp TestException
.endif
.endproc

;; Exception 8: two exceptions at once.
;; Also: EXC_08 (PCAT86)
.proc Exception8
    mov al, $98
.if VERSION >= 2
    jmps TestException
.else
    jmp TestException
.endif
.endproc

;; Exception 9: the coprocessor went past a segment's end.
;; Also: EXC_09 (PCAT86)
.proc Exception9
    mov al, $99
.if VERSION >= 2
    jmps TestException
.else
    jmp TestException
.endif
.endproc

;; Exception 10: a bad task state.
;; Also: EXC_10 (PCAT86)
.proc Exception10
    mov al, $9A
.if VERSION >= 2
    jmps TestException
.else
    jmp TestException
.endif
.endproc

;; Exception 11: a segment that isn't there.
;; Also: EXC_11 (PCAT86)
.proc Exception11
    mov al, $9B
.if VERSION >= 2
    jmps TestException
.else
    jmp TestException
.endif
.endproc

;; Exception 12: past the stack's end.
;; Also: EXC_12 (PCAT86)
.proc Exception12
    mov al, $9C
.if VERSION >= 2
    jmps TestException
.else
    jmp TestException
.endif
.endproc

;; Exception 13: a wrong access.
;; Also: EXC_13 (PCAT86)
.proc Exception13
    mov al, $9D
    jmps TestException
.if VERSION = 1
    nop
.endif
.endproc

;; Interrupt 14, which the 80286 doesn't make.
;; Also: EXC_14 (PCAT86)
.proc Exception14
    mov al, $9E
    jmps TestException
.if VERSION = 1
    nop
.endif
.endproc

;; Interrupt 15, which the 80286 doesn't make.
;; Also: EXC_15 (PCAT86)
.proc Exception15
    mov al, $9F
    jmps TestException
.if VERSION = 1
    nop
.endif
.endproc

;; Exception 16: an error of the coprocessor.
;; Also: EXC_16 (PCAT86)
.proc Exception16
    mov al, $A0
    jmps TestException
.if VERSION = 1
    nop
.endif
.endproc

;; Interrupt 17, which the 80286 doesn't make.
;; Also: EXC_17 (PCAT86)
.proc Exception17
    mov al, $A1
    jmps TestException
.if VERSION = 1
    nop
.endif
.endproc

;; Interrupt 18, which the 80286 doesn't make.
;; Also: EXC_18 (PCAT86)
.proc Exception18
    mov al, $A2
    jmps TestException
.if VERSION = 1
    nop
.endif
.endproc

;; Interrupt 19, which the 80286 doesn't make. In the 1984 version its number is one too low, and so are the numbers up
;; to interrupt 38's.
;; Also: EXC_19 (PCAT86)
.proc Exception19
.if VERSION >= 2
    mov al, $A3
    jmps TestException
.else
    mov al, $A2
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 20, which the 80286 doesn't make.
;; Also: EXC_20 (PCAT86)
.proc Exception20
.if VERSION >= 2
    mov al, $A4
    jmps TestException
.else
    mov al, $A3
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 21, which the 80286 doesn't make.
;; Also: EXC_21 (PCAT86)
.proc Exception21
.if VERSION >= 2
    mov al, $A5
    jmps TestException
.else
    mov al, $A4
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 22, which the 80286 doesn't make.
;; Also: EXC_22 (PCAT86)
.proc Exception22
.if VERSION >= 2
    mov al, $A6
    jmps TestException
.else
    mov al, $A5
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 23, which the 80286 doesn't make.
;; Also: EXC_23 (PCAT86)
.proc Exception23
.if VERSION >= 2
    mov al, $A7
    jmps TestException
.else
    mov al, $A6
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 24, which the 80286 doesn't make.
;; Also: EXC_24 (PCAT86)
.proc Exception24
.if VERSION >= 2
    mov al, $A8
    jmps TestException
.else
    mov al, $A7
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 25, which the 80286 doesn't make.
;; Also: EXC_25 (PCAT86)
.proc Exception25
.if VERSION >= 2
    mov al, $A9
    jmps TestException
.else
    mov al, $A8
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 26, which the 80286 doesn't make.
;; Also: EXC_26 (PCAT86)
.proc Exception26
.if VERSION >= 2
    mov al, $AA
    jmps TestException
.else
    mov al, $A9
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 27, which the 80286 doesn't make.
;; Also: EXC_27 (PCAT86)
.proc Exception27
.if VERSION >= 2
    mov al, $AB
    jmps TestException
.else
    mov al, $AA
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 28, which the 80286 doesn't make.
;; Also: EXC_28 (PCAT86)
.proc Exception28
.if VERSION >= 2
    mov al, $AC
    jmps TestException
.else
    mov al, $AB
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 29, which the 80286 doesn't make.
;; Also: EXC_29 (PCAT86)
.proc Exception29
.if VERSION >= 2
    mov al, $AD
    jmps TestException
.else
    mov al, $AC
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 30, which the 80286 doesn't make.
;; Also: EXC_30 (PCAT86)
.proc Exception30
.if VERSION >= 2
    mov al, $AE
    jmps TestException
.else
    mov al, $AD
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 31, which the 80286 doesn't make.
;; Also: EXC_31 (PCAT86)
.proc Exception31
.if VERSION >= 2
    mov al, $AF
    jmps TestException
.else
    mov al, $AE
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 32, for the tests' own use.
;; Also: SYS_32 (PCAT86)
.proc TestInterrupt32
.if VERSION >= 2
    mov al, $B0
    jmps TestException
.else
    mov al, $AF
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 33, for the tests' own use.
;; Also: SYS_33 (PCAT86)
.proc TestInterrupt33
.if VERSION >= 2
    mov al, $B1
    jmps TestException
.else
    mov al, $B0
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 34, for the tests' own use.
;; Also: SYS_34 (PCAT86)
.proc TestInterrupt34
.if VERSION >= 2
    mov al, $B2
    jmps TestException
.else
    mov al, $B1
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 35, for the tests' own use.
;; Also: SYS_35 (PCAT86)
.proc TestInterrupt35
.if VERSION >= 2
    mov al, $B3
    jmps TestException
.else
    mov al, $B2
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 36, for the tests' own use.
;; Also: SYS_36 (PCAT86)
.proc TestInterrupt36
.if VERSION >= 2
    mov al, $B4
    jmps TestException
.else
    mov al, $B3
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 37, for the tests' own use.
;; Also: SYS_37 (PCAT86)
.proc TestInterrupt37
.if VERSION >= 2
    mov al, $B5
    jmps TestException
.else
    mov al, $B4
    jmps TestException
    nop
.endif
.endproc

;; Interrupt 38, for the tests' own use.
;; Also: SYS_38 (PCAT86)
.proc TestInterrupt38
.if VERSION >= 2
    mov al, $B6
.else
    mov al, $B5
    jmps TestException
    nop
.endif
.endproc

;; Takes any of the interrupts above: if it is the one that is expected, clears the number to expect in the page
;; register $8B, and returns.
;; In: AL = the interrupt's number, from $90, the page register $8B = the one that is expected
;; Out: AX = $0100 if it was expected, ES = a good segment after one of the 80286's own
;; Also: TEST_EXC (PCAT86)
.proc TestException
    out Checkpoint, al
.if VERSION >= 2
    cmp al, $AF                         ; not one of the 80286's own
.else
    cmp al, $AE
.endif
    ja Compare

    ; The segment of the test may have what caused the exception. The next try finds it good.
    push ds
.if VERSION >= 2
    push 8
    pop ds
.else
    push ax
    mov ax, GDT_SELECTOR
    mov ds, ax
.endif
    mov word [ES_SELECTOR+DescriptorLimit], SEGMENT_64K
    mov byte [ES_SELECTOR+DescriptorAccess], DATA_ACCESS
.if VERSION >= 2
    push 72
    pop es
.else
    mov ax, ES_SELECTOR
    mov es, ax
    pop ax
.endif
    pop ds

    ; Some exceptions leave an error code above the address to return to. Drop it: when the second word isn't the
    ; BIOS's selector, the first one was it.
    pop dx
    pop cx
    push cx
    cmp cx, 64
    jnz Compare
    push dx                             ; no error code
    ;; Also: TEST_EXC0 (PCAT86)
    Compare:
    xchg ah, al
    in al, $8B
    cmp al, ah
    jz Expected
    ;; Also: TEST_EXC1 (PCAT86)
    NotExpected:
    in al, Checkpoint                   ; the interrupt's own number, written above, so this never halts
    cmp al, $3B
    jb Halt
    iret
    ;; Also: TEST_EXC2 (PCAT86)
    Halt:
    xchg ah, al
    out Checkpoint, al
    hlt
    jmps Halt
    ;; Also: TEST_EXC3 (PCAT86)
    Expected:
    sub al, al
    out $8B, al
    mov ax, $0100
    iret
.endproc
