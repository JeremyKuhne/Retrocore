; retrocore: style=strict

;; Going into the 80286's protected mode for the tests of an IBM PC AT.

;; Builds the tables of interrupts and of descriptors for the tests, and goes into protected mode, at the caller in the
;; segment <ROM_SELECTOR>. SS and the other segments stay as they are, with the addresses that they had.
;; Out: DI = after the tables, ES = 0, DS = <BIOS_SEGMENT>, interrupt = clear
;; Keeps: BP
;; Also: SYSINIT1 (PCAT86)
.proc EnterTestMode
    cli
    push bp
    mov al, $81
    out Checkpoint, al
    call BuildGates
    mov bp, di                          ; after the table of interrupts

    ; The pointer to it, of three words. The table of descriptors takes its place then.
    mov ax, IDT_LENGTH
    stosw
    mov ax, TestIdt
    stosw
    mov ax, 0
    stosw
    es
    lidt [bp+0]
    mov di, bp
    mov di, TestGdt
    call CopyDescriptors
    mov bp, di                          ; after the table of descriptors
    mov ax, TestDescriptorsEnd-TestDescriptors
    stosw
    mov ax, TestGdt
    stosw
    mov ax, 0
    stosw
    es
    lgdt [bp+0]
    mov di, bp
    stosw                               ; two words of it cleared
    stosw
    mov di, bp
    pop bp
    mov ax, PROTECTED_MODE
    lmsw ax
    ; The jump gives CS a selector, and drops the instructions that were read in the other mode.
    jmpf ROM_SELECTOR:Entered-ROM_BASE
    Entered:
    mov al, $85
    out Checkpoint, al
    ret
.endproc

.if VERSION = 1
.include "TestDescriptors.asm"
.endif

;; Copies the tests' descriptors to memory.
;; In: DS = <BIOS_SEGMENT>, ES:DI = the place
;; Out: DI = after them
;; Also: GDT_BLD (PCAT86)
.proc CopyDescriptors
    mov si, TestDescriptors-ROM_BASE
    mov cx, (TestDescriptorsEnd-TestDescriptors)/2
    rep
    movsw
    ret
.endproc

;; Builds the table of the interrupts' gates: 32 for the 80286's own, seven for the tests, and all others to one that
;; does nothing.
;; Out: ES = 0, DI = after the table, DS = <BIOS_SEGMENT>
;; Also: SIDT_BLD (PCAT86)
.proc BuildGates
    mov si, ExceptionOffsets-ROM_BASE
    mov ax, cs
    mov ds, ax
    mov di, TestIdt
    sub ax, ax
    mov es, ax
    mov bx, ROM_SELECTOR
    mov dh, TRAP_GATE
    mov dl, 0                           ; no words to copy
    mov cx, 32
    ;; Also: LOW_IDT (PCAT86)
    NextException:
    movsw
    mov ax, bx
    stosw
    mov ax, dx
    stosw
    mov ax, 0
    stosw
    loop NextException
    mov cx, 256-32
    mov bp, FreeGate-ROM_BASE
    ;; Also: HIGH_IDT (PCAT86)
    NextFree:
    mov si, bp                          ; the offset, the selector, and no words with an interrupt's gate
    movsw
    movsw
    movsw
    stosw                               ; and 0
    loop NextFree
    es
    mov word [TestIdt+32*8], TestInterrupt32-ROM_BASE
    es
    mov word [TestIdt+33*8], TestInterrupt33-ROM_BASE
    es
    mov word [TestIdt+34*8], TestInterrupt34-ROM_BASE
    es
    mov word [TestIdt+35*8], TestInterrupt35-ROM_BASE
    es
    mov word [TestIdt+36*8], TestInterrupt36-ROM_BASE
    es
    mov word [TestIdt+37*8], TestInterrupt37-ROM_BASE
    es
    mov word [TestIdt+38*8], TestInterrupt38-ROM_BASE
    ret
.endproc

;; An interrupt that the tests don't expect does nothing.
;; Also: IRET_ADDR (PCAT86)
.proc IgnoreInterrupt
    iret
.endproc

.if VERSION >= 2
.include "TestDescriptors.asm"
.endif

;; Where the first 32 interrupts go.
;; Also: SYS_IDT_OFFSETS (PCAT86)
ExceptionOffsets:
    .word Exception0-ROM_BASE
    .word Exception1-ROM_BASE
    .word Exception2-ROM_BASE
    .word Exception3-ROM_BASE
    .word Exception4-ROM_BASE
    .word Exception5-ROM_BASE
    .word Exception6-ROM_BASE
    .word Exception7-ROM_BASE
    .word Exception8-ROM_BASE
    .word Exception9-ROM_BASE
    .word Exception10-ROM_BASE
    .word Exception11-ROM_BASE
    .word Exception12-ROM_BASE
    .word Exception13-ROM_BASE
    .word Exception14-ROM_BASE
    .word Exception15-ROM_BASE
    .word Exception16-ROM_BASE
    .word Exception17-ROM_BASE
    .word Exception18-ROM_BASE
    .word Exception19-ROM_BASE
    .word Exception20-ROM_BASE
    .word Exception21-ROM_BASE
    .word Exception22-ROM_BASE
    .word Exception23-ROM_BASE
    .word Exception24-ROM_BASE
    .word Exception25-ROM_BASE
    .word Exception26-ROM_BASE
    .word Exception27-ROM_BASE
    .word Exception28-ROM_BASE
    .word Exception29-ROM_BASE
    .word Exception30-ROM_BASE
    .word Exception31-ROM_BASE

;; The gate of the interrupts that the tests don't use.
;; Also: FREE_INTS (PCAT86)
FreeGate:
    .word IgnoreInterrupt-ROM_BASE
    .word ROM_SELECTOR
    .byte 0, INTERRUPT_GATE
