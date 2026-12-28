; retrocore: style=strict

;; The areas of memory after BASIC's variables: the program, its variables, the edited line with the workspace, and the
;; screen's text. Each starts where the one before it ends.

;; Ends the screen's text with a <NEWLINE> for each line that is left.
;;
;; It exchanges the registers, and returns so: the values for the screen are in BC and DE then.
;; In: DE' = where the text ends; B' = the lines left with this one; C' = the column
;; Out: DisplayEnd = DE = the end of the text; B = 0
.proc FillScreen
    EXX
    XOR A
    CP B
    JR Z,Done                           ; there is none
    CP C
    LD A,NEWLINE
    JR Z,Count                          ; this one has ended already
    Next:
    LD [DE],A
    INC DE
    Count:
    DJNZ Next
    Done:
    LD [DisplayEnd],DE
    RET
.endproc

;; Makes room in one of the areas, by moving up all that follows. It doesn't test whether there is any.
;; In: HL = the byte that the room goes before; BC = how many bytes
;; Out: HL = the byte before the room; DE = the room's last byte; BC = 0
;; Keeps: A
.proc MakeRoom
    CALL MovePointers
    LD HL,[DisplayEnd]
    EX DE,HL
    LDDR
    RET
.endproc

;; Changes the pointers from <VariablesStart> to <DisplayEnd> that are past a place, as what follows it moves.
;; In: HL = the place; BC = by how much, which can be negative
;; Out: HL = the place; DE = the old end of the screen's text; BC = the bytes from the one to the other, both included
;; Keeps: A
.proc MovePointers
    PUSH AF
    PUSH HL
    LD HL,VariablesStart
    LD A,POINTER_COUNT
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
    PointerDone:
    INC HL
    DEC A
    JR NZ,Next
    EX DE,HL                            ; HL = the last pointer's old value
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

;; Finds a line, or the first one after it.
;; In: HL = the number
;; Out: HL = the line; DE = the one before, or the program's start; BC = the number; zero = set if it has that number
.proc FindLine
    PUSH HL
    LD HL,ProgramStart
    LD D,H
    LD E,L
    NextLine:
    POP BC
    EX DE,HL
    CALL CompareLineNumber
    RET NC                              ; it is this one or the one after
    PUSH BC
    CALL FindNext
    JR NextLine
.endproc

;; Compares a line's number, and leaves HL at the line.
;; In: HL = the line; BC = the number
;; Out: zero = set if it is the one; carry = set if the line's is lower
;; Keeps: BC, DE
.proc CompareLineNumber
    LD A,[HL]
    CP B
    RET NZ
    INC HL
    LD A,[HL]
    DEC HL
    CP C
    RET
.endproc

;; Finds the end of a line or a variable.
;; In: HL = the line or the variable
;; Out: DE = the next one; BC = the length; HL = as it was
.proc FindNext
    PUSH HL
    LD A,[HL]
    ADD A,A
    JP M,Number                         ; bit 6 is set: a number
    JR C,StringOrArray                  ; bit 7 is set: a string or an array

    ; A line. It ends with a <NEWLINE>.
    INC HL
    LD A,NEWLINE
    FindEnd:
    INC HL
    LD B,A                              ; BC is enough for any line, but only 256 to 511 for a string
    CPIR
    JR HaveEnd
    Number:
    LD BC,LOOP_SIZE/2-1                 ; words after the first one
    JR C,TestLongName                   ; a FOR loop's variable
    LD C,B
    TestLongName:
    RLA

    ; Carry becomes bit 5 of the first letter, 0 for a long name, and then bit 7, which only the last letter has.
    NextLetter:
    RLA
    INC HL
    LD A,[HL]
    JR NC,NextLetter
    JR AddWords
    StringOrArray:
    AND $40                             ; bit 5 of the kind: an array
    LD A,END_OF_STRING
    JR Z,FindEnd                        ; a string
    INC HL
    LD A,[HL]                           ; the highest subscript
    INC HL
    LD B,0
    LD C,A
    AddWords:
    INC BC
    ADD HL,BC
    ADD HL,BC
    HaveEnd:
    POP DE
    ;; Subtracts two addresses.
    ;; In: HL = the higher; DE = the lower
    ;; Out: BC = HL - DE; HL and DE = exchanged
    GetDistance:
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    ADD HL,DE
    EX DE,HL
    RET
.endproc

;; The statement CLEAR: takes out the variables, but for the <VARIABLES_END>.
.proc ClearStatement
    LD HL,[EditLine]
    DEC HL
    LD DE,[VariablesStart]
.endproc

;; Takes the bytes from DE up to HL out of an area.
;; In: DE = the first byte; HL = the first one that stays
;; Out: HL = the place where they were
.proc ReclaimUpTo
    CALL FindNext::GetDistance
.endproc

;; Takes bytes out of an area, by moving down all that follows them.
;; In: HL = the first byte; BC = how many
;; Out: HL = the place where they were
.proc Reclaim
    PUSH BC
    LD A,B
    CPL
    LD B,A
    LD A,C
    CPL
    LD C,A
    INC BC                              ; BC = -BC
    CALL MovePointers
    EX DE,HL
    POP HL
    ADD HL,DE                           ; HL = after them; DE = the first byte
    PUSH DE
    LDIR
    POP HL
    RET
.endproc
