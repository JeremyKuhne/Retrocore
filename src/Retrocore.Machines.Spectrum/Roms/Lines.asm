; retrocore: style=strict

;; The program's lines and the variables as pieces of memory: finding them, going from one to the next, and taking them
;; out.

;; Finds a line, or the first one after it.
;; In: HL = the number
;; Out: HL = the line; DE = the one before, or the program's start; BC = the number; zero = set if it has that number
;; Also: LINE_ADDR (SPECROM)
.proc FindLine
    PUSH HL
    LD HL,[ProgramStart]
    LD D,H
    LD E,L
    ;; Also: LINE_AD_1 (SPECROM)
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
;; Also: CP_LINES (SPECROM)
.proc CompareLineNumber
    LD A,[HL]
    CP B
    RET NZ
    INC HL
    LD A,[HL]
    DEC HL
    CP C
    RET
    INC HL                              ; not used
    INC HL
    INC HL
.endproc

;; Finds a statement in a line, by its number or its keyword.
;;
;; It steps over quotes and numbers.
;; In: HL = the byte before the line's text; D = the number, or 0 for any; E = the keyword, or 0
;; Out: carry = set if the line ended first; zero = set if the number came to 0, which without carry means that its
;; statement was found, and with it that it would be the next one, clear if the keyword was found; TextPointer = before
;; the statement with the number, or the keyword; D = the number, less 1 for each statement come to and for the end
;; Also: EACH_STMT (SPECROM)
.proc FindStatement
    LD [TextPointer],HL
    LD C,0
    ;; Also: EACH_S_1 (SPECROM)
    NextStatement:
    DEC D
    RET Z                               ; it has come to the number
    RST $20
    CP E
    JR NZ,SkipNumbers                   ; it doesn't start with the keyword
    AND A
    RET
    ;; Also: EACH_S_2 (SPECROM)
    NextCharacter:
    INC HL
    LD A,[HL]
    ;; Also: EACH_S_3 (SPECROM)
    SkipNumbers:
    CALL SkipNumber
    LD [TextPointer],HL
    CP '"'
    JR NZ,TestEnd
    DEC C                               ; C is odd within quotes
    ;; Also: EACH_S_4 (SPECROM)
    TestEnd:
    CP ':'
    JR Z,StatementEnd
    CP Token::THEN
    JR NZ,TestLineEnd
    ;; Also: EACH_S_5 (SPECROM)
    StatementEnd:
    BIT 0,C
    JR Z,NextStatement
    ;; Also: EACH_S_6 (SPECROM)
    TestLineEnd:
    CP Control::ENTER
    JR NZ,NextCharacter
    DEC D
    SCF
    RET
.endproc

;; Finds the end of a line or a variable.
;; In: HL = the line or the variable
;; Out: DE = the next one; BC = the length; HL = as it was
;; Also: NEXT_ONE (SPECROM)
.proc FindNext
    PUSH HL
    LD A,[HL]
    CP $40
    JR C,Line                           ; a line
    BIT 5,A
    JR Z,WithLength                     ; a string or an array: its length follows
    ADD A,A
    JP M,NumberLength                   ; a number with a name of one letter
    CCF                                 ; carry = clear: a longer name isn't a FOR loop's
    ;; Also: NEXT_O_1 (SPECROM)
    NumberLength:
    LD BC,NUMBER_SIZE
    JR NC,NextLetter
    LD C,LOOP_SIZE                      ; a FOR loop's variable
    ;; Also: NEXT_O_2 (SPECROM)
    NextLetter:
    RLA                                 ; bit 7 is set in the last letter
    INC HL
    LD A,[HL]
    JR NC,NextLetter
    JR Add
    ;; Also: NEXT_O_3 (SPECROM)
    Line:
    INC HL
    ;; Also: NEXT_O_4 (SPECROM)
    WithLength:
    INC HL
    LD C,[HL]
    INC HL
    LD B,[HL]
    INC HL
    ;; Also: NEXT_O_5 (SPECROM)
    Add:
    ADD HL,BC
    POP DE
.endproc

;; Subtracts two addresses.
;; In: HL = the higher; DE = the lower
;; Out: BC = HL - DE; HL and DE = exchanged
;; Also: DIFFER (SPECROM)
.proc GetDistance
    AND A
    SBC HL,DE
    LD B,H
    LD C,L
    ADD HL,DE
    EX DE,HL
    RET
.endproc

;; Takes the bytes from DE up to HL out of an area.
;; In: DE = the first byte; HL = the first one that stays
;; Out: HL = the place where they were
;; Also: RECLAIM_1 (SPECROM)
.proc ReclaimUpTo
    CALL GetDistance
.endproc

;; Takes bytes out of an area, by moving down all that follows them.
;; In: HL = the first byte; BC = how many
;; Out: HL = the place where they were
;; Also: RECLAIM_2 (SPECROM)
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

;; Gets the number at the start of the edited line.
;; Out: BC = the number, or 0 if there is none; TextPointer = after it
;; Errors: Nonsense in BASIC
;; Also: E_LINE_NO (SPECROM)
.proc GetEditedLineNumber
    LD HL,[EditLine]
    DEC HL
    LD [TextPointer],HL
    RST $20
    LD HL,CalculatorCells               ; the calculator's stack is not in use, but there is no room for it yet
    LD [CalculatorTop],HL
    CALL ReadDigits
    CALL PopWord
    JR C,Check
    LD HL,-10000 & $FFFF
    ADD HL,BC
    ;; Also: E_L_1 (SPECROM)
    Check:
    JP C,GetNumber::Nonsense
    JP ClearCalculator
.endproc

;; Prints a line number, or a statement's, with nothing before it.
;; In: BC = the number; one of $8000 and above, for the edited line, is shown as 0
;; Also: OUT_NUM_1 (SPECROM)
.proc PrintLineNumber
    PUSH DE
    PUSH HL
    XOR A
    BIT 7,B
    JR NZ,LastDigit
    LD H,B
    LD L,C
    LD E,$FF
    JR Digits
    ;; Prints the number of the line at HL, with spaces before it, up to four characters.
    ;; Also: OUT_NUM_2 (SPECROM)
    PrintAtHl:
    PUSH DE
    LD D,[HL]
    INC HL
    LD E,[HL]
    PUSH HL
    EX DE,HL
    LD E,' '
    ;; Also: OUT_NUM_3 (SPECROM)
    Digits:
    LD BC,-1000 & $FFFF
    CALL PrintPlace
    LD BC,-100 & $FFFF
    CALL PrintPlace
    LD C,<-10
    CALL PrintPlace
    LD A,L                              ; the last digit
    ;; Also: OUT_NUM_4 (SPECROM)
    LastDigit:
    CALL PrintDigit
    POP HL
    POP DE
    RET
.endproc
