; retrocore: style=strict

;; The statements PRINT, LPRINT, PLOT, UNPLOT and SCROLL.

;; The statement LPRINT.
;; Also: LPRINT (ZX81ROM)
.proc LprintStatement
    SET TO_PRINTER,[IY+Flags-ErrorNumber]
    ;; The statement PRINT.
    ;; Also: PRINT (ZX81ROM)
    PrintStatement:
    LD A,[HL]
    CP NEWLINE
    JP Z,EndPrint
    ;; Prints an item: AT, TAB or an expression, or does what a `;` or a `,` before it asks for.
    ;; Also: PRINT_1 (ZX81ROM)
    NextItem:
    SUB ','
    ADC A,0                             ; both become 0, with carry = set for `;`
    JR Z,Separator
    CP Token::AT-','
    JR NZ,TestTab
    RST $20
    CALL GetNumber
    CP ','
    JP NZ,GetNumber::Nonsense
    RST $20
    CALL GetNumber
    CALL OnlyWhenRunning
    RST $28
    .byte CalcOp::EXCHANGE
    .byte CalcOp::END
    CALL GetCoordinates
    CALL SetPosition
    JR AfterItem
    ;; Also: NOT_AT (ZX81ROM)
    TestTab:
    CP Token::TAB-','
    JR NZ,Expression
    RST $20
    CALL GetNumber
    CALL OnlyWhenRunning
    CALL GetSignedByte
    JP NZ,GetWord::OutOfRange
    AND SCREEN_COLUMNS-1
    LD C,A
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR Z,ToColumn
    SUB [IY+PrinterColumn-ErrorNumber]  ; the printer's column is before it, or it prints the line
    SET 7,A
    ADD A,<PrinterBuffer
    CALL NC,PrintBuffer
    ;; Also: TAB_TEST (ZX81ROM)
    ToColumn:
    ADD A,[IY+PrintColumn-ErrorNumber]
    CP COLUMN_0                         ; carry = set if the place is past the column
    LD A,[PrintLine]
    SBC A,1                             ; the next line, then; for the printer the screen's place still counts here
    CALL SetPosition::SetLine
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    JR AfterItem
    ;; Also: NOT_TAB (ZX81ROM)
    Expression:
    CALL Evaluate
    CALL PrintValue
    ;; Also: PRINT_ON (ZX81ROM)
    AfterItem:
    RST $18
    SUB ','
    ADC A,0
    JR Z,Separator
    CALL EndOfStatement
    JP EndPrint
    ;; Also: SPACING (ZX81ROM)
    Separator:
    CALL NC,NextField
    RST $20
    CP NEWLINE
    RET Z                               ; no new line after the last `;` or `,`
    JP NextItem
.endproc

;; Goes on with <LprintStatement::AfterItem> in place of its caller if the program isn't running.
;; Also: SYNTAX_ON (ZX81ROM)
.proc OnlyWhenRunning
    CALL IsRunning
    RET NZ
    POP HL
    JR LprintStatement::AfterItem
.endproc

;; Prints the value of an expression, if the program runs.
;; Also: PRINT_STK (ZX81ROM)
.proc PrintValue
    CALL ReturnUnlessRunning
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    CALL Z,PopFive
    JR Z,String
    JP PrintNumber
    ;; Also: PR_STR_1 (ZX81ROM)
    Quote:
    LD A,'"'
    ;; Also: PR_STR_2 (ZX81ROM)
    Print:
    RST $10
    ;; Also: PR_STR_3 (ZX81ROM)
    NextCharacter:
    LD DE,[ErrorPosition]               ; the text's address is here, as it is corrected if the text moves
    ;; Prints a string.
    ;; In: DE = the text; BC = its length
    ;; Also: PR_STR_4 (ZX81ROM)
    String:
    LD A,B
    OR C
    DEC BC
    RET Z
    LD A,[DE]
    INC DE
    LD [ErrorPosition],DE
    BIT 6,A
    JR Z,Print
    CP Token::QUOTES                    ; the picture of a quote in a string
    JR Z,Quote
    PUSH BC
    CALL PrintToken
    POP BC
    JR NextCharacter
.endproc

;; Starts a new line, if the program runs.
;; Also: PRINT_END (ZX81ROM)
.proc EndPrint
    CALL ReturnUnlessRunning
    LD A,NEWLINE
    RST $10
    RET
.endproc

;; Goes to the next half of the line, for a `,`.
;; Also: FIELD (ZX81ROM)
.proc NextField
    CALL ReturnUnlessRunning
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    XOR A                               ; at least one space
    RST $10
    LD BC,[PrintColumn]
    LD A,C
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR Z,TestHalf
    LD A,<(PrinterBuffer+COLUMN_0)
    SUB [IY+PrinterColumn-ErrorNumber]
    ;; Also: CENTRE (ZX81ROM)
    TestHalf:
    LD C,COLUMN_0-SCREEN_COLUMNS/2
    CP C
    JR NC,SetColumn
    LD C,COLUMN_0-SCREEN_COLUMNS        ; the line's end
    ;; Also: RIGHT (ZX81ROM)
    SetColumn:
    CALL SetPosition::SetPlace
    RET
.endproc

;; The statements PLOT and UNPLOT: set or clear a quarter of a character's square, from 0, 0 at the bottom left up to
;; 63, 43.
;; Errors: Integer out of range
;; Also: PLOT_UNP_ (ZX81ROM)
.proc PlotStatement
    CALL GetCoordinates
    LD [PlotPosition],BC
    LD A,2*SCREEN_LINES-1
    SUB B
    JP C,GetWord::OutOfRange
    LD B,A

    ; A = the quarter's bit in a graphic character: 1 and 2 for the upper ones, 4 and 8 for the lower ones.
    LD A,1
    SRA B
    JR NC,HaveRow
    LD A,4
    ;; Also: COLUMNS (ZX81ROM)
    HaveRow:
    SRA C
    JR NC,HaveBit
    RLCA
    ;; Also: FIND_ADDR (ZX81ROM)
    HaveBit:
    PUSH AF
    CALL SetPosition

    ; Gets the quarters that are black. Codes from $80 have the fourth one, and the others inverse.
    LD A,[HL]
    RLCA
    CP $10                              ; another character counts as a space: B is still 0
    JR NC,TestStatement
    RRCA
    JR NC,HaveQuarters
    XOR $8F
    ;; Also: SQ_SAVED (ZX81ROM)
    HaveQuarters:
    LD B,A
    ;; Also: TABLE_PTR (ZX81ROM)
    TestStatement:
    LD DE,UnplotSyntax
    LD A,[SyntaxPointer]
    SUB E
    JP M,Plot                           ; it is before that: PLOT
    POP AF
    CPL
    AND B
    JR Store
    ;; Also: PLOT (ZX81ROM)
    Plot:
    POP AF
    OR B
    ;; Also: UNPLOT (ZX81ROM)
    Store:
    CP 8
    JR C,Print
    XOR $8F
    ;; Also: PLOT_END (ZX81ROM)
    Print:
    EXX                                 ; RST 10 keeps the other set's HL only
    RST $10
    EXX
    RET
.endproc

;; Takes two numbers off the calculator's stack.
;; Out: B = the last one without its sign; D = its sign, 1 or -1; C = the other without its sign; E = its sign
;; Errors: Integer out of range
;; Also: STK_TO_BC (ZX81ROM)
.proc GetCoordinates
    CALL GetSignedByte
    LD B,A
    PUSH BC
    CALL GetSignedByte
    LD E,C
    POP BC
    LD D,C
    LD C,A
    RET
.endproc

;; Takes a number off the calculator's stack.
;; Out: A = the number without its sign; C = 1 or -1, its sign
;; Errors: Integer out of range
;; Also: STK_TO_A (ZX81ROM)
.proc GetSignedByte
    CALL PopByte
    JP C,GetWord::OutOfRange
    LD C,1
    RET Z
    LD C,<-1
    RET
.endproc

;; The statement SCROLL: moves the screen up by a line, and sets the place for PRINT to its last one.
;; Also: SCROLL (ZX81ROM)
.proc ScrollStatement
    LD B,[IY+LowerLines-ErrorNumber]
    LD C,COLUMN_0
    CALL SetScreenPosition
    CALL MakeOneSpace                   ; an empty line, of a <NEWLINE> only
    LD A,[HL]
    LD [DE],A
    INC [IY+PrintLine-ErrorNumber]
    LD HL,[DisplayFile]
    INC HL
    LD D,H
    LD E,L
    CPIR                                ; the first line goes
    JP ClearScreen::ReclaimUpTo
.endproc
