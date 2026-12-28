; retrocore: style=strict

;; The edited line, the workspace after it, and the calculator's stack: makes them empty, and makes room there.

;; Makes room at the end of the workspace, for <Restart30>, with the count of bytes and <EditLine> on the stack.
;; Out: DE = the first of them; HL = the last
;; Errors: Out of memory
;; Also: RESERVE (ZX81ROM)
.proc MakeWorkspace
    LD HL,[CalculatorStack]
    DEC HL                              ; the room goes before the last byte, which is copied too
    CALL MakeOneSpace::MakeRoom
    INC HL
    INC HL
    POP BC
    LD [EditLine],BC                    ; if it was empty it has moved, but the room is in it
    POP BC
    EX DE,HL
    INC HL
    RET
.endproc

;; The statement CLEAR: clears the variables.
;; Also: CLEAR (ZX81ROM)
.proc ClearStatement
    LD HL,[VariablesStart]
    LD [HL],VARIABLES_END
    INC HL
    LD [EditLine],HL
    ;; Makes the workspace and the calculator's stack empty.
    ;; Also: X_TEMP (ZX81ROM)
    ClearWorkspace:
    LD HL,[EditLine]
    ;; Makes the calculator's stack start, and end, at HL.
    ;; Also: SET_STK_B (ZX81ROM)
    SetStack:
    LD [CalculatorStack],HL
    ;; Makes it end at HL.
    ;; Also: SET_STK_E (ZX81ROM)
    SetTop:
    LD [CalculatorTop],HL
    RET
.endproc

;; Makes the edited line empty, with only the cursor, and gives it the two lowest lines of the screen.
;; Also: CURSOR_IN (ZX81ROM)
.proc StartEditLine
    LD HL,[EditLine]
    LD [HL],CURSOR_CODE
    INC HL
    LD [HL],NEWLINE
    INC HL
    LD [IY+LowerLines-ErrorNumber],2
    JR ClearStatement::SetStack
.endproc

;; Makes the calculator's stack empty, and gives it back its usual memory.
;; Keeps: A, BC, DE
;; Also: SET_MEM (ZX81ROM)
.proc ClearCalculator
    LD HL,CalculatorCells
    LD [CalculatorMemory],HL
    LD HL,[CalculatorStack]
    JR ClearStatement::SetTop
.endproc

;; Takes the edited line out, up to HL.
;; In: HL = the first byte that stays
;; Also: RECLAIM_3 (ZX81ROM)
.proc ReclaimEditLine
    LD DE,[EditLine]
    JP ClearScreen::ReclaimUpTo
.endproc

;; Tests whether a character is a letter.
;; In: A = the character
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL
;; Also: ALPHA (ZX81ROM)
.proc IsLetter
    CP 'A'
    JR IsLetterOrDigit::TestEnd
.endproc

;; Tests whether a character is a letter or a digit.
;; In: A = the character
;; Out: carry = set if it is
;; Keeps: A, BC, DE, HL
;; Also: ALPHANUM (ZX81ROM)
.proc IsLetterOrDigit
    CP '0'
    ;; Also: ALPHA_2 (ZX81ROM)
    TestEnd:
    CCF
    RET NC
    CP 'Z'+1
    RET
.endproc
