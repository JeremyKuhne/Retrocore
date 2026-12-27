; retrocore: style=strict

;; Goes from the stack and page of the editor to those of BASIC, and back.

;; Leaves the editor's page and stack for page 0 and BASIC's stack.
;; Keeps: BC, DE, HL
.proc UseBasicStack
    EX AF,AF'
    LD A,THIS_ROM
    DI
    CALL SelectBank
    POP AF
    LD [CallTarget],HL                  ; HL, for now
    LD HL,[OtherStack]
    LD [OtherStack],SP
    LD SP,HL
    EI
    LD HL,[CallTarget]
    PUSH AF
    EX AF,AF'
    RET
.endproc

;; Writes the bank register, with interrupts off.
;; In: A = the value
;; Keeps: A, BC
.proc SelectBank
    PUSH BC
    LD BC,BankPort
    OUT [C],A
    LD [BankSwitch],A
    POP BC
    RET
.endproc

;; Goes to the editor's page, 7, and its stack, from those of BASIC.
;; Keeps: BC, DE, HL
.proc UseEditorStack
    EX AF,AF'
    DI
    POP AF
    LD [CallTarget],HL                  ; HL, for now
    LD HL,[OtherStack]
    LD [OtherStack],SP
    LD SP,HL
    LD HL,[CallTarget]
    PUSH AF
    LD A,THIS_ROM|EDITOR_PAGE
    CALL SelectBank
    EI
    EX AF,AF'
    RET
.endproc
