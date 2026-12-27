; retrocore: style=strict

;; The stack for the calls of +3DOS.
;;
;; The disk commands use <EditorStack> then. Its bytes go to page 7, so that +3DOS has the whole of it.

;; Goes to an empty stack for a call of +3DOS. <UseEditorStack> has been called before.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc UseDosStack
    DI
    LD [DosHL],HL
    PUSH AF
    POP HL
    LD [DosAF],HL
    LD [DosDE],DE
    LD [DosBC],BC
    LD HL,EditorStack
    LD DE,DosStackCopy
    LD BC,DOS_STACK_SIZE
    LDDR
    POP BC                              ; the return address
    LD [DosCallerStack],SP
    LD HL,EditorStack
    LD SP,HL
    PUSH BC
    LD BC,[DosBC]
    LD DE,[DosDE]
    LD HL,[DosAF]
    PUSH HL
    POP AF
    LD HL,[DosHL]
    EI
    RET
.endproc

;; Goes back to the stack before <UseDosStack>.
;; Keeps: AF, BC, DE, HL, IX, IY
.proc LeaveDosStack
    DI
    LD [DosHL],HL
    PUSH AF
    POP HL
    LD [DosAF],HL
    LD [DosDE],DE
    LD [DosBC],BC
    POP HL                              ; the return address
    LD [DosReturn],HL
    LD HL,DosStackCopy
    LD DE,EditorStack
    LD BC,DOS_STACK_SIZE
    LDDR
    LD HL,[DosCallerStack]
    LD SP,HL
    LD HL,[DosReturn]
    PUSH HL
    LD BC,[DosBC]
    LD DE,[DosDE]
    LD HL,[DosAF]
    PUSH HL
    POP AF
    LD HL,[DosHL]
    EI
    RET
.endproc
