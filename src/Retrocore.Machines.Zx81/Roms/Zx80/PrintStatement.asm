; retrocore: style=strict

;; What the statement PRINT prints: values, commas and the end of a line, and CLS.
;;
;; Between two PRINTs the place on the screen is in <PrintColumn>, <PrintLine> and <LowerLinesStart>.

;; Loads the place for PRINT, or returns from the routine that calls it, if the program isn't running.
;; Out: DE' = where the next character goes; BC' = its line and column
;; Keeps: A, BC, DE
.proc LoadPrintPlace
    BIT RUNNING,[IY+Flags-ErrorNumber]
    POP HL                              ; the caller's return
    RET Z
    EXX
    LD DE,[LowerLinesStart]
    LD BC,[PrintColumn]
    EXX
    ;; Goes to HL, for the function USR too.
    GoToHl:
    JP [HL]
.endproc

;; Prints the value of an expression.
;; In: Value = the value; Flags = <IS_NUMBER> has its type
;; Errors: Out of screen, Out of memory
.proc PrintValue
    BIT NO_ERROR,[IY]
    RET Z
    CALL LoadPrintPlace
    LD HL,[Value]
    BIT IS_NUMBER,[IY+Flags-ErrorNumber]
    JR Z,NextCharacter
    LD B,H
    LD C,L
    CALL PrintNumber
    JR PrintNewLine::Printed
    Character:
    RST $10
    Printed:
    JR NC,ScreenFull
    NextCharacter:
    LD A,[HL]
    INC HL
    CP END_OF_STRING
    JR Z,StorePrintPlace
    BIT 6,A                             ; bit 6 is set in the tokens from $C0 on
    JR Z,Character
    CALL PrintToken
    JR Printed
.endproc

;; Ends a line of the screen.
;; Errors: Out of screen, Out of memory
.proc PrintNewLine
    CALL LoadPrintPlace
    LD A,NEWLINE
    CALL PrintCharacter
    Printed:
    JR C,StorePrintPlace
.endproc

;; Reports that the screen is full.
.proc ScreenFull
    RST $08
    .byte ErrorCode::OUT_OF_SCREEN
.endproc

;; Goes on to the next of a line's four parts, for a comma in PRINT.
;; Errors: Out of screen, Out of memory
.proc PrintComma
    CALL LoadPrintPlace
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    NextSpace:
    XOR A
    RST $10
    JR NC,ScreenFull
    EXX
    LD A,C
    EXX
    DEC A
    AND 7                               ; each part has 8 characters
    JR NZ,NextSpace
.endproc

;; Stores the place for the next PRINT.
;; In: DE' = where the next character goes; BC' = its line and column
.proc StorePrintPlace
    EXX
    EX DE,HL
    Store:
    LD [PrintColumn],BC
    LD [LowerLinesStart],HL
    LD [DisplayEnd],HL
    RET
.endproc

;; The statement CLS: clears the screen, which is then a <NEWLINE> only, until <FillScreen> ends it.
;; Out: HL = where the first character goes; B = <TEXT_LINES> less 1
.proc ClearScreen
    LD HL,[DisplayFile]
    LD [HL],NEWLINE
    INC HL
    LD BC,((TEXT_LINES-1)<<8)|COLUMN_0
    JR StorePrintPlace::Store
.endproc
