; retrocore: style=strict
;; The fetch: every handler ends by jumping to one of these entries, which step <InstructionPointer> past the p-code it
;; ran and run the next. Each puts the opcode's offset in <OpcodeTable> into the JMP it ends with. From 1.2 the entries
;; that step fetch the next p-code themselves, unless the step crosses a page.
.scope Fetch

;; Steps <InstructionPointer> past a 3-byte p-code and runs the next.
Skip3:
    lda InstructionPointer
    clc
    adc #3
    sta InstructionPointer
.if VERSION >= 120
    bcs Skip3Page
    ldy BreakFlag
    bne Break
    lda (InstructionPointer),y
    bpl SmallConstant
    asl a
    sta Skip3Jump+1

;; The jump to the opcode's routine, whose address <Skip3> sets.
Skip3Jump:
    jmp (OpcodeTable)
.else
    bcc Next
.endif

    ; INC leaves carry set, so this always branches.
Skip3Page:
    inc InstructionPointer+1
    bcs Next

;; Steps <InstructionPointer> past a 2-byte p-code and runs the next.
Skip2:
    lda InstructionPointer
    clc
    adc #2
    sta InstructionPointer
.if VERSION >= 120
    bcs Skip2Page
    ldy BreakFlag
    bne Break
    lda (InstructionPointer),y
    bpl SmallConstant
    asl a
    sta Skip2Jump+1

;; The jump to the opcode's routine, whose address <Skip2> sets.
Skip2Jump:
    jmp (OpcodeTable)
.else
    bcc Next
.endif

    ; INC leaves carry set, so this always branches.
Skip2Page:
    inc InstructionPointer+1
    bcs Next

;; <SLDC> 0-127, which <Next> comes to itself: pushes the opcode, as a word.
;; In: A = the opcode, Y = 0
;; Also: SLDC (A3PTRM)
SmallConstant:
    tax
    tya
    pha
    txa
    pha

;; Steps <InstructionPointer> past a 1-byte p-code and runs the next. NOP runs only this.
;; Also: NOP (A3PTRM, UCSD20)
Skip1:
    inc InstructionPointer
.if VERSION >= 120
    beq Skip1Page
    ldy BreakFlag
    bne Break
    lda (InstructionPointer),y
    bpl SmallConstant
    asl a
    sta Skip1Jump+1

;; The jump to the opcode's routine, whose address <Skip1> sets.
Skip1Jump:
    jmp (OpcodeTable)
.else
    bne Next
.endif
Skip1Page:
    inc InstructionPointer+1

;; Runs the p-code at <InstructionPointer>: <SLDC> 0-127 here, and the rest through <OpcodeTable>. When the break key
;; has been pressed, reports <ExecutionError::Interrupted> instead.
Next:
    ; Fetch the opcode.
    ldy BreakFlag
    bne Break
    lda (InstructionPointer),y
    bpl SmallConstant

    ; Its offset in OpcodeTable is the opcode times 2, less 256.
    asl a
    sta NextJump+1

;; The jump to the opcode's routine, whose address <Next> sets.
NextJump:
    jmp (OpcodeTable)

Break:
    jmp ExecutionError::Interrupted
.endscope
