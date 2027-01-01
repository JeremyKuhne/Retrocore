; retrocore: style=strict

;; The end of the ROM: the vectors, the printing of the screen, and the first instruction.

; The characters are the same as the PC's.
.include "../Bios/Font.asm"

;; Where the PC's BIOS has <ClockServices>, for programs that go there.
.proc OldClock
    jmp ClockServices
.endproc

    .res $FFEA5-*, $CC

;; Where the PC's BIOS has <TimerInterrupt>, for programs that go there.
.proc OldTimer
    jmp TimerInterrupt
.endproc

    .res $FFEF3-*, $CC

;; The offsets of the vectors of interrupts 8 to $1F, which are in <BIOS_SEGMENT>, or 0 where the BIOS has nothing.
;; Also: VECTOR_TABLE (PCTR83)
VectorTable:
    .word OldTimer-ROM_BASE             ; 8, the timer
    .word OldKeyboardInterrupt-ROM_BASE ; 9, the keyboard
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word UnexpectedInterrupt-ROM_BASE
    .word OldDisketteInterrupt-ROM_BASE ; $0E, the diskette
    .word UnexpectedInterrupt-ROM_BASE
    .word OldDisplay-ROM_BASE           ; $10, the display
    .word ReadEquipment-ROM_BASE
    .word ReadMemorySize-ROM_BASE
    .word OldDiskette-ROM_BASE
    .word OldSerial-ROM_BASE
    .word OldSystem-ROM_BASE
    .word OldKeyboard-ROM_BASE
    .word OldPrinter-ROM_BASE
    .word 0                             ; $18, Cassette BASIC, which has a segment of its own
    .word BootServices-ROM_BASE
    .word OldClock-ROM_BASE
    .word UnexpectedInterrupt::Return-ROM_BASE ; $1B, for a program, when Ctrl and Break are pressed
    .word UnexpectedInterrupt::Return-ROM_BASE ; $1C, for a program, at each tick
    .word ModeTables-ROM_BASE           ; $1D, <ModeTableVector>
    .word DisketteTable-ROM_BASE        ; $1E, <DisketteTableVector>
    .word 0                             ; $1F, <FontVector>, none

;; An interrupt that nothing expects: turns it off, when it is one of the hardware's, and keeps which it was in
;; <InterruptSeen>.
;; Keeps: AX, DX, DS
;; Also: D11 (XTTR83)
.proc UnexpectedInterrupt
    push ds
    call SetDataSegment
    push ax
    mov al, $0B                         ; <InterruptControl> gives the interrupt that is being served
    out InterruptControl, al
    nop
    in al, InterruptControl
    mov ah, al
    or al, ah
    jnz Mask
    mov ah, $FF                         ; none is, so a program called it
    jmps Keep
    ;; Also: HW_INT (XTTR83)
    Mask:
    in al, InterruptMask
    or al, ah
    out InterruptMask, al
    mov al, END_OF_INTERRUPT
    out InterruptControl, al
    ;; Also: SET_INTR_FLAG (XTTR83)
    Keep:
    mov [InterruptSeen], ah
    pop ax
    pop ds
    ;; The interrupts that a program may take have only this, until it does.
    ;; Also: DUMMY_RETURN (XTTR83)
    Return:
    iret
.endproc

    .res $FFF53-*, $CC

;; Where the PC's BIOS has the interrupt that does nothing.
.proc OldReturn
    iret
.endproc

;; Interrupt 5: prints the screen's text. <PrintScreenState> is 1 meanwhile, 0 when it is done, and $FF after an error.
;; Keeps: all
;; Also: PRINT_SCREEN_1 (PCAT86)
.proc PrintScreen
    push ds
    call SetDataSegment
    cmp byte [PrintScreenState], 1
    je Return                           ; it prints already
    mov byte [PrintScreenState], 1
    sti
    push ax
    push bx
    push cx
    push dx
    mov ah, $0F
    int $10
    mov cl, ah                          ; the columns
    mov ch, [LastRow]
    inc ch
    xor dx, dx
    mov ah, 2
    int $17                             ; is the printer there?
    xor ah, $80
    test ah, $A0                        ; busy or without paper
    jnz NoPrinter
    call PrintNewLine
    push cx
    mov ah, 3                           ; where the cursor is
    int $10
    pop cx
    push dx
    xor dx, dx
    ;; Also: PRI10 (PCAT86)
    NextCharacter:
    mov ah, 2
    int $10
    mov ah, 8
    int $10
    or al, al
    jnz HaveCharacter                   ; 0 prints as a space
    mov al, ' '
    ;; Also: PRI20 (PCAT86)
    HaveCharacter:
    push dx
    xor dx, dx
    xor ah, ah
    int $17
    pop dx
    test ah, $29                        ; without paper, an error, or a time out
    jnz Failed
    inc dl
    cmp cl, dl
    jnz NextCharacter
    xor dl, dl
    mov ah, dl
    push dx
    call PrintNewLine
    pop dx
    inc dh
    cmp ch, dh
    jnz NextCharacter
    pop dx
    mov ah, 2
    int $10
    cli
    mov byte [PrintScreenState], 0
    jmps Done
    ;; Also: PRI70 (PCAT86)
    Failed:
    pop dx
    mov ah, 2
    int $10
    ;; Also: PRI80 (PCAT86)
    NoPrinter:
    cli
    mov byte [PrintScreenState], $FF
    ;; Also: PRI90 (PCAT86)
    Done:
    pop dx
    pop cx
    pop bx
    pop ax
    Return:
    pop ds
    iret
.endproc

;; Goes to a new line on the printer.
;; Keeps: CX
;; Also: CRLF (PCAT86)
.proc PrintNewLine
    xor dx, dx
    mov ax, CARRIAGE_RETURN
    int $17
    mov ax, LINE_FEED
    int $17
    ret
.endproc

    .res $FFFF0-*, $CC

;; The first instruction after a reset, where the 8088 starts.
;; Also: P_O_R (XTTR86)
.proc PowerOn
    jmpf BIOS_SEGMENT:TestProcessor-ROM_BASE
.endproc

;; When the BIOS was made, for programs that want to know which one it is.
ReleaseDate:
.if VERSION >= 2
    .byte "05/09/86"
.else
    .byte "01/10/86"
.endif
    .byte $CC

;; Which machine it is, for programs: an XT with one of the BIOSes of 1986.
MachineModel:
    .byte XT_MODEL

;; Makes the sum of the ROM's bytes 0, together with Cassette BASIC.
RomChecksum:
.if VERSION >= 2
    .byte $12
.else
    .byte $A3
.endif
