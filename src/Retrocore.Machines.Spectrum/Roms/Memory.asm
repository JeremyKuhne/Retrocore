; retrocore: style=strict

;; The areas of memory, which move as they grow: the channels, the program, the variables, the edited line, the
;; workspace, and the calculator's stack, each starting where the one before ends.

;; Makes room for a byte.
;; In: HL = the byte that the room goes before
;; Out: HL = the byte before the room; DE = the room
;; Errors: Out of memory
;; Also: ONE_SPACE (SPECROM)
.proc MakeOneSpace
    LD BC,1
.endproc

;; Makes room in one of the areas, by moving all that follows up to the calculator's stack.
;; In: HL = the byte that the room goes before; BC = how many bytes
;; Out: HL = the byte before the room; DE = the room's last byte; BC = 0
;; Errors: Out of memory
;; Also: MAKE_ROOM (SPECROM)
.proc MakeRoom
    PUSH HL
    CALL TestRoom
    POP HL
    CALL MovePointers
    LD HL,[CalculatorTop]
    EX DE,HL
    ;; 128 BASIC, in the other ROM, starts here.
    Move:
    LDDR
    RET
.endproc

;; Changes the 14 pointers from <VariablesStart> to <CalculatorTop> that are past a place, as what follows it moves.
;; In: HL = the place; BC = by how much, which can be negative
;; Out: HL = the place; DE = the old end of the calculator's stack; BC = the bytes from the one to the other, both
;; included
;; Also: POINTERS (SPECROM)
.proc MovePointers
    PUSH AF
    PUSH HL
    LD HL,VariablesStart
    LD A,POINTER_COUNT
    ;; Also: PTR_NEXT (SPECROM)
    Next:
    LD E,[HL]
    INC HL
    LD D,[HL]
    EX [SP],HL                          ; HL = the place again; the stack has the pointer's address
    AND A
    SBC HL,DE
    ADD HL,DE
    EX [SP],HL
    JR NC,PointerDone                   ; this one is not past it
    PUSH DE
    EX DE,HL
    ADD HL,BC
    EX DE,HL
    LD [HL],D
    DEC HL
    LD [HL],E
    INC HL
    POP DE
    ;; Also: PTR_DONE (SPECROM)
    PointerDone:
    INC HL
    DEC A
    JR NZ,Next
    EX DE,HL                            ; HL = the last pointer's old value, the stack's end
    POP DE
    POP AF
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    INC BC
    ADD HL,DE
    EX DE,HL
    RET
.endproc

;; The line number 0, for <GetLineNumber>.
;; Also: LINE_ZERO (SPECROM)
NoLine:
    .word 0

;; Gets the number of the line before, as there is none at HL: falls into <GetLineNumber>, once more with 0 after it.
;; In: DE = the line before
;; Also: LINE_NO_A (SPECROM)
.proc GetPreviousLineNumber
    EX DE,HL
    LD DE,NoLine
.endproc

;; Gets a line's number, or if there is no line at HL that of the line before, or 0.
;; In: HL = the line; DE = the line before
;; Out: DE = the number; HL = the number's second byte
;; Also: LINE_NO (SPECROM)
.proc GetLineNumber
    LD A,[HL]
    AND $C0
    JR NZ,GetPreviousLineNumber         ; the program's end
    LD D,[HL]
    INC HL
    LD E,[HL]
    RET
.endproc

;; Makes room at the end of the workspace, for <Restart30>, with the count of bytes and <WorkspaceStart> on the stack.
;; Out: DE = the first of them; HL = the last
;; Errors: Out of memory
;; Also: RESERVE (SPECROM)
.proc MakeWorkspace
    LD HL,[CalculatorStack]
    DEC HL                              ; the room goes before the last byte, which is copied too
    CALL MakeRoom
    INC HL
    INC HL
    POP BC
    LD [WorkspaceStart],BC              ; it has moved, but the room is in it
    POP BC
    EX DE,HL
    INC HL
    RET
.endproc

;; Makes the edited line, the workspace and the calculator's stack empty.
;; Also: SET_MIN (SPECROM)
.proc ClearAfterProgram
    LD HL,[EditLine]
    LD [HL],Control::ENTER
    LD [Cursor],HL
    INC HL
    LD [HL],VARIABLES_END
    INC HL
    LD [WorkspaceStart],HL
.endproc

;; Makes the workspace and the calculator's stack empty.
;; Also: SET_WORK (SPECROM)
.proc ClearWorkspace
    LD HL,[WorkspaceStart]
    LD [CalculatorStack],HL
.endproc

;; Makes the calculator's stack empty, and gives it back its usual memory.
;; Keeps: BC, DE
;; Also: SET_STK (SPECROM)
.proc ClearCalculator
    LD HL,[CalculatorStack]
    LD [CalculatorTop],HL
    PUSH HL
    LD HL,CalculatorCells
    LD [CalculatorMemory],HL
    POP HL
    RET
.endproc

;; Takes the edited line out, up to HL. Nothing calls it.
;; In: HL = the first byte that stays
;; Also: REC_EDIT (SPECROM)
.proc DropEditLine
    LD DE,[EditLine]
    JP ReclaimUpTo
.endproc

;; Finds a byte in a table of pairs. It is entered at <FindInTable::Start>.
;; Also: INDEXER_1 (SPECROM)
.proc FindInTable
    INC HL
    ;; In: C = the byte; HL = the table, which ends with a 0
    ;; Out: carry = set if it is there; HL = the second byte of its pair
    ;; Also: INDEXER (SPECROM)
    Start:
    LD A,[HL]
    AND A
    RET Z
    CP C
    INC HL
    JR NZ,FindInTable
    SCF
    RET
.endproc
