; retrocore: style=strict

;; The areas of memory after BASIC's variables: the program, the screen's text, the variables, the edited line with the
;; workspace, and the calculator's stack. Each starts where the one before it ends.

;; Makes room for a byte.
;; In: HL = the byte that the room goes before
;; Out: HL = the byte before the room; DE = the room
;; Errors: Out of memory
;; Also: ONE_SPACE (ZX81ROM)
.proc MakeOneSpace
    LD BC,1
    ;; Makes room in one of the areas, by moving all that follows up to the calculator's stack.
    ;; In: HL = the byte that the room goes before; BC = how many bytes
    ;; Out: HL = the byte before the room; DE = the room's last byte; BC = 0
    ;; Errors: Out of memory
    ;; Also: MAKE_ROOM (ZX81ROM)
    MakeRoom:
    PUSH HL
    CALL GoSubStatement::TestRoom
    POP HL
    CALL MovePointers
    LD HL,[CalculatorTop]
    EX DE,HL
    LDDR
    RET
.endproc

;; Changes the pointers from <DisplayFile> to <CalculatorTop> that are past a place, as what follows it moves.
;; In: HL = the place; BC = by how much, which can be negative
;; Out: HL = the place; DE = the old end of the calculator's stack; BC = the bytes from the one to the other, both
;; included
;; Also: POINTERS (ZX81ROM)
.proc MovePointers
    PUSH AF
    PUSH HL
    LD HL,DisplayFile
    LD A,POINTER_COUNT
    ;; Also: NEXT_PTR (ZX81ROM)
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
    ;; Also: PTR_DONE (ZX81ROM)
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

;; Finds a line, or the first one after it.
;; In: HL = the number
;; Out: HL = the line; DE = the one before, or the program's start; BC = the number; zero = set if it has that number
;; Also: LINE_ADDR (ZX81ROM)
.proc FindLine
    PUSH HL
    LD HL,ProgramStart
    LD D,H
    LD E,L
    ;; Also: NEXT_TEST (ZX81ROM)
    NextLine:
    POP BC
    CALL CompareLineNumber
    RET NC                              ; it is this one or the one after
    PUSH BC
    CALL FindNext
    EX DE,HL
    JR NextLine
.endproc

;; Compares a line's number, and leaves HL at the line.
;; In: HL = the line; BC = the number
;; Out: zero = set if it is the one; carry = set if the line's is lower
;; Keeps: BC, DE
;; Also: CP_LINES (ZX81ROM)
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
;; Also: NEXT_ONE (ZX81ROM)
.proc FindNext
    PUSH HL
    LD A,[HL]
    CP $40
    JR C,Line                           ; a line
    BIT 5,A
    JR Z,WithLength                     ; a string or an array: its length follows
    ADD A,A
    JP M,NumberLength                   ; a number with a name of one letter
    CCF                                 ; carry = clear: a number with a longer name
    ;; Also: NEXT_FIVE (ZX81ROM)
    NumberLength:
    LD BC,NUMBER_SIZE
    JR NC,NextLetter
    LD C,LOOP_SIZE                      ; a FOR loop's variable
    ;; Also: NEXT_LETT (ZX81ROM)
    NextLetter:
    RLA                                 ; bit 7 is set in the last letter
    INC HL
    LD A,[HL]
    JR NC,NextLetter
    JR Add
    ;; Also: LINES (ZX81ROM)
    Line:
    INC HL
    ;; Also: BIT_5_NIL (ZX81ROM)
    WithLength:
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    ;; Also: NEXT_ADD (ZX81ROM)
    Add:
    ADD HL,BC
    POP DE
.endproc

;; Subtracts two addresses.
;; In: HL = the higher; DE = the lower
;; Out: BC = HL - DE; HL and DE = exchanged
;; Also: DIFFER (ZX81ROM)
.proc GetDistance
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    ADD HL,DE
    EX DE,HL
    RET
.endproc

;; Clears the editor's lines of the screen, and sets the place for PRINT to the start of the second of them, below an
;; empty line.
;; Also: LINE_ENDS (ZX81ROM)
.proc ClearLowerLines
    LD B,[IY+LowerLines-ErrorNumber]
    PUSH BC
    CALL ClearScreen::ClearLines
    POP BC
    DEC B
    JR ClearScreen::ClearLines
.endproc

;; The statement CLS: clears the screen.
;;
;; With less than 3.25K of RAM its lines become empty, and otherwise they get all their spaces.
;; Also: CLS (ZX81ROM)
.proc ClearScreen
    LD B,TEXT_LINES
    ;; Clears the lowest B lines.
    ;; Also: B_LINES (ZX81ROM)
    ClearLines:
    RES TO_PRINTER,[IY+Flags-ErrorNumber]
    LD C,COLUMN_0
    PUSH BC
    CALL SetScreenPosition
    POP BC
    LD A,[MemoryEnd+1]
    CP FULL_SCREEN_RAM
    JR C,Collapse
    SET NOT_AT_BOTTOM,[IY+PrintLine-ErrorNumber]
    ;; Also: CLEAR_LOC (ZX81ROM)
    NextSpace:
    XOR A                               ; a space
    CALL PrintCharacter::Space
    LD HL,[PrintColumn]
    LD A,L
    OR H
    AND %01111110                       ; a line less than 2 and column 0 or 1: the end
    JR NZ,NextSpace
    JP SetScreenPosition
    ;; Also: COLLAPSED (ZX81ROM)
    Collapse:
    LD D,H
    LD E,L
    DEC HL                              ; HL = the <NEWLINE> before the lines
    LD C,B
    LD B,0
    LDIR                                ; each line's <NEWLINE>
    LD HL,[VariablesStart]              ; what is left goes
    ;; Takes the bytes from DE up to HL out of an area.
    ;; In: DE = the first byte; HL = the first one that stays
    ;; Out: HL = the place where they were
    ;; Also: RECLAIM_1 (ZX81ROM)
    ReclaimUpTo:
    CALL GetDistance
    ;; Takes bytes out of an area, by moving down all that follows them.
    ;; In: HL = the first byte; BC = how many
    ;; Out: HL = the place where they were
    ;; Also: RECLAIM_2 (ZX81ROM)
    Reclaim:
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

;; Gets the number at the start of the edited line, unless that is the answer to INPUT.
;; Out: BC = the number, or 0 if there is none; TextPointer = after it; zero = clear for INPUT
;; Errors: Nonsense in BASIC
;; Also: E_LINE_NO (ZX81ROM)
.proc GetEditedLineNumber
    LD HL,[EditLine]
    CALL AdvanceText::SetPointer
    RST $18
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    RET NZ
    LD HL,CalculatorCells               ; the calculator's stack is not in use, but there is no room for it yet
    LD [CalculatorTop],HL
    CALL ReadDigits
    CALL PopWord
    JR C,Check
    LD HL,-10000 & $FFFF
    ADD HL,BC
    ;; Also: NO_NUMBER (ZX81ROM)
    Check:
    JP C,GetNumber::Nonsense
    CP A                                ; zero = set
    JP ClearCalculator
.endproc

;; Prints a line's number, with nothing before it.
;; In: BC = the number; one of $8000 and above, for the edited line, is shown as 0
;; Keeps: DE, HL
;; Also: OUT_NUM (ZX81ROM)
.proc PrintLineNumber
    PUSH DE
    PUSH HL
    XOR A
    BIT 7,B
    JR NZ,Ones
    LD H,B
    LD L,C
    LD E,$FF
    JR Thousands
    ;; Prints the number of the line at HL, with spaces before it, up to four characters.
    ;; In: HL = the line
    ;; Out: HL = the address of its number's low byte
    ;; Also: OUT_NO (ZX81ROM)
    PrintAtHl:
    PUSH DE
    LD D,[HL]
    INC HL
    LD E,[HL]
    PUSH HL
    EX DE,HL
    LD E,' '
    ;; Also: THOUSAND (ZX81ROM)
    Thousands:
    LD BC,-1000 & $FFFF
    CALL PrintPlace
    LD BC,-100 & $FFFF
    CALL PrintPlace
    LD C,<-10
    CALL PrintPlace
    LD A,L
    ;; Also: UNITS (ZX81ROM)
    Ones:
    CALL PrintDigit
    POP HL
    POP DE
    RET
.endproc

;; Returns from the routine that calls it, if the program isn't running.
;; Also: UNSTACK_Z (ZX81ROM)
.proc ReturnUnlessRunning
    CALL IsRunning
    POP HL                              ; the caller's return
    RET Z
    JP [HL]
.endproc
