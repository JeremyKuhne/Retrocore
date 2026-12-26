; retrocore: style=strict
;; The interrupt vector for programs that read the language card's RAM.

;; Copies the interrupt vector from ROM to the language card's RAM, of main and of auxiliary memory, so that an
;; interrupt reaches the firmware while a program reads that RAM.
;; Keeps: X
;; Also: MOVEIRQ (IICREF84)
.proc CopyInterruptVector
    jsr SwitchRomIn
    lda AuxZeroPageState
    asl a
    ldy #1

    ;; Also: MIRQLP (IICREF84)
    Next:
    lda IrqVector,y
    sta AuxZeroPageOn
    sta IrqVector,y
    sta AuxZeroPageOff
    sta IrqVector,y
    dey
    bpl Next
    bcc Done
    sta AuxZeroPageOn

    ;; Also: MIRQSTD (IICREF84)
    Done:
    jmp RestoreLanguageCard
.endproc
