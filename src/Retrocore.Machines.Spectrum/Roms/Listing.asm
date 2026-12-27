; retrocore: style=strict

;; Listing the program: LIST, LLIST, and the listing that the editor shows.

;; Lists the program for the editor, with the current line on the screen.
;;
;; <TopLine> becomes the current line if that is above it, and moves on if there are more than 704 bytes, a screen of 22
;; lines, between the two. The listing ends when the screen is full: <CheckScroll> takes the stack from <ListStack>
;; and returns to what called this.
;; Also: AUTO_LIST (SPECROM)
.proc ListForEditor
    LD [ListStack],SP
    LD [IY+ScreenFlags-ErrorNumber],1<<AUTOMATIC_LIST
    CALL ClearAll
    SET LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    LD B,[IY+LowerLines-ErrorNumber]
    CALL ClearLines
    RES LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    SET SCREEN_USED,[IY+MoreFlags-ErrorNumber] ; the next line that runs clears it
    LD HL,[EditedLine]
    LD DE,[TopLine]
    AND A
    SBC HL,DE
    ADD HL,DE
    JR C,FromCurrent                    ; the current line comes first
    PUSH DE
    CALL FindLine                       ; HL = the current line's address
    LD DE,22*COLUMNS
    EX DE,HL
    SBC HL,DE
    EX [SP],HL
    CALL FindLine                       ; HL = the top line's
    POP BC
    ;; Also: AUTO_L_1 (SPECROM)
    NextLine:
    PUSH BC
    CALL FindNext
    POP BC
    ADD HL,BC                           ; HL = this line's address + 704 - the current line's
    JR C,FromTop                        ; it is near enough
    EX DE,HL
    LD D,[HL]
    INC HL
    LD E,[HL]
    DEC HL
    LD [TopLine],DE                     ; the next line is the top one
    JR NextLine
    ;; Also: AUTO_L_2 (SPECROM)
    FromCurrent:
    LD [TopLine],HL
    ;; Also: AUTO_L_3 (SPECROM)
    FromTop:
    LD HL,[TopLine]
    CALL FindLine
    JR Z,List                           ; it is there; else the one before is the first
    EX DE,HL
    ;; Also: AUTO_L_4 (SPECROM)
    List:
    CALL ListAll
    RES AUTOMATIC_LIST,[IY+ScreenFlags-ErrorNumber] ; it all fitted
    RET
.endproc

;; The statement LLIST: lists the program on the printer.
;; Also: LLIST (SPECROM)
.proc LlistStatement
    LD A,PRINTER_STREAM
    JR ListStatement::ToStream
.endproc

;; The statement LIST: lists the program, from a line or from the start.
;;
;; The line becomes the editor's current one.
;; Also: LIST (SPECROM)
.proc ListStatement
    LD A,SCREEN_STREAM
    ;; Also: LIST_1 (SPECROM)
    ToStream:
    LD [IY+ScreenFlags-ErrorNumber],0
    CALL IsRunning
    CALL NZ,OpenChannel
    RST $18
    CALL SelectStream
    JR C,WithoutStream                  ; no #
    RST $18
    CP ';'
    JR Z,GetLine
    CP ','
    JR NZ,FromStart
    ;; Also: LIST_2 (SPECROM)
    GetLine:
    RST $20
    CALL GetNumber
    JR HaveLine
    ;; Also: LIST_3 (SPECROM)
    FromStart:
    CALL GetNumberOrZero::Zero
    JR HaveLine
    ;; Also: LIST_4 (SPECROM)
    WithoutStream:
    CALL GetNumberOrZero
    ;; Also: LIST_5 (SPECROM)
    HaveLine:
    CALL EndOfStatement
    ;; 128 BASIC, in the other ROM, starts here.
    FromNumber:
    CALL GetWord
    LD A,B
    AND $3F                             ; no higher than 16383
    LD H,A
    LD L,C
    LD [EditedLine],HL
    CALL FindLine
.endproc

;; Lists lines up to the end of the program, or for the editor up to the end of the screen.
;; In: HL = the first line
;; Also: LIST_ALL (SPECROM)
.proc ListAll
    LD E,1                              ; the current line is still to come
    ;; Also: LIST_ALL_1 (SPECROM)
    NextLine:
    CALL ListLine
    RST $10                             ; ENTER
    BIT AUTOMATIC_LIST,[IY+ScreenFlags-ErrorNumber]
    JR Z,NextLine
    LD A,[LowerLines]
    SUB [IY+PrintColumn+1-ErrorNumber]
    JR NZ,NextLine                      ; the upper part isn't full
    XOR E
    RET Z                               ; the current line has been shown
    PUSH HL
    PUSH DE
    LD HL,TopLine
    CALL GetNextLineNumber              ; the top line is the next one now, as the screen is to scroll
    POP DE
    POP HL
    JR NextLine
.endproc

;; Lists a line.
;;
;; At the program's end it returns to what called the routine that called this one.
;; In: HL = the line; E = 1 if the lines before it were before the current one
;; Out: HL = the next line; A = <Control::ENTER>; E = 0 if the line is after the current one, 1 if it is before it
;; Also: OUT_LINE (SPECROM)
.proc ListLine
    LD BC,[EditedLine]
    CALL CompareLineNumber              ; zero = set for the current line, carry for one before it
    LD D,'>'
    JR Z,HaveMarker
    LD DE,0
    RL E
    ;; Also: OUT_LINE1 (SPECROM)
    HaveMarker:
    LD [IY+LoopCounter-ErrorNumber],E   ; for CheckScroll
    LD A,[HL]
    CP $40
    POP BC
    RET NC                              ; the program's end
    PUSH BC
    CALL PrintLineNumber::PrintAtHl
    INC HL
    INC HL
    INC HL
    RES NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    LD A,D
    AND A
    JR Z,AfterMarker
    RST $10
    ;; Lists the line's text at HL, for the editor's own line too.
    ;; Also: OUT_LINE2 (SPECROM)
    Text:
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber] ; no space before the first word
    ;; Also: OUT_LINE3 (SPECROM)
    AfterMarker:
    PUSH DE
    EX DE,HL
    RES IN_QUOTES,[IY+MoreFlags-ErrorNumber]
    LD HL,Flags
    RES 2,[HL]
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    JR Z,NextCharacter
    SET 2,[HL]                          ; INPUT's line has no keywords
    ;; Also: OUT_LINE4 (SPECROM)
    NextCharacter:
    LD HL,[ErrorPosition]
    AND A
    SBC HL,DE
    JR NZ,AfterError                    ; the error isn't here
    LD A,'?'
    CALL PrintFlashing
    ;; Also: OUT_LINES (SPECROM)
    AfterError:
    CALL PrintCursor
    EX DE,HL
    LD A,[HL]
    CALL SkipNumber                     ; goes past a number's hidden form
    INC HL
    CP Control::ENTER
    JR Z,Done
    EX DE,HL
    CALL PrintListed
    JR NextCharacter
    ;; Also: OUT_LINE6 (SPECROM)
    Done:
    POP DE
    RET
.endproc

;; Goes past a number's hidden form.
;; In: HL = the character; A = the character
;; Out: HL = the one after the number, if it was <Control::NUMBER>; A = that one
;; Also: NUMBER (SPECROM)
.proc SkipNumber
    CP Control::NUMBER
    RET NZ
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    INC HL
    LD A,[HL]
    RET
.endproc

;; Prints a character that flashes: the cursor, or the `?` of an error.
;; In: A = the character
;; Also: OUT_FLASH (SPECROM)
.proc PrintFlashing
    EXX
    LD HL,[TemporaryColors]
    PUSH HL
    RES 7,H
    SET 7,L
    LD [TemporaryColors],HL
    LD HL,PrintFlags
    LD D,[HL]
    PUSH DE
    LD [HL],0                           ; no OVER, and no INVERSE
    CALL PrintCharacter
    POP HL
    LD [IY+PrintFlags-ErrorNumber],H
    POP HL
    LD [TemporaryColors],HL
    EXX
    RET
.endproc

;; Prints the cursor, if this is its place: K, L or C, or E or G in those modes.
;;
;; It also has the keyboard give keywords or letters, by <PRINT_L_MODE>, as the listing has set it here.
;; In: DE = the place in the line
;; Keeps: DE
;; Also: OUT_CURS (SPECROM)
.proc PrintCursor
    LD HL,[Cursor]
    AND A
    SBC HL,DE
    RET NZ
    LD A,[KeyboardMode]
    RLC A
    JR Z,LetterMode
    ADD A,'G'-4                         ; E for 1, G for 2
    JR Print
    ;; Also: OUT_C_1 (SPECROM)
    LetterMode:
    LD HL,Flags
    RES 3,[HL]
    LD A,'K'
    BIT 2,[HL]
    JR Z,Print
    SET 3,[HL]
    INC A
    BIT CAPS_LOCK,[IY+MoreFlags-ErrorNumber]
    JR Z,Print
    LD A,'C'
    ;; Also: OUT_C_2 (SPECROM)
    Print:
    PUSH DE
    CALL PrintFlashing
    POP DE
    RET
.endproc

;; Goes to the next line's number.
;; In: HL = the address of a variable with a line's number
;; Out: DE = the number of the line after it; the variable has it too, but not during `INPUT`
;; Also: LN_FETCH (SPECROM)
.proc GetNextLineNumber
    LD E,[HL]
    INC HL
    LD D,[HL]
    PUSH HL
    EX DE,HL
    INC HL
    CALL FindLine
    CALL GetLineNumber
    POP HL
    ;; Stores DE at HL and the byte before, but not during `INPUT`.
    ;; Also: LN_STORE (SPECROM)
    Store:
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    RET NZ
    LD [HL],D
    DEC HL
    LD [HL],E
    RET
.endproc

;; Prints the character for a digit that is a 0 at a number's start, if there is to be one.
;; In: E = the character, or $FF for none
;; Also: OUT_SP_2 (SPECROM)
.proc PrintLeadingSpace
    LD A,E
    AND A
    RET M
    JR PrintListed
.endproc

;; Prints a digit of a number, or for a 0 at its start what E says.
;; In: HL = the number; BC = the digit's place: -1000, -100 or -10; E = a space, `0` or $FF
;; Out: HL = what is left; E = `0` once a digit that is not a leading 0 was printed
;; Also: OUT_SP_NO (SPECROM)
.proc PrintPlace
    XOR A
    ;; Also: OUT_SP_1 (SPECROM)
    Subtract:
    ADD HL,BC
    INC A
    JR C,Subtract
    SBC HL,BC
    DEC A
    JR Z,PrintLeadingSpace
    JP PrintDigit
.endproc

;; Prints a character of a line, and keeps track of whether a keyword can come next, for the cursor.
;; In: A = the character
;; Also: OUT_CHAR (SPECROM)
.proc PrintListed
    CALL IsNotDigit
    JR NC,Print                         ; a digit
    CP ' '+1
    JR C,Print
    RES PRINT_L_MODE,[IY+Flags-ErrorNumber]
    CP Token::THEN
    JR Z,Print
    CP ':'
    JR NZ,NotColon
    BIT INPUT_MODE,[IY+AssignmentFlags-ErrorNumber]
    JR NZ,NoKeyword
    BIT IN_QUOTES,[IY+MoreFlags-ErrorNumber]
    JR Z,Print                          ; it ends a statement
    JR NoKeyword
    ;; Also: OUT_CH_1 (SPECROM)
    NotColon:
    CP '"'
    JR NZ,NoKeyword
    PUSH AF
    LD A,[MoreFlags]
    XOR 1<<IN_QUOTES
    LD [MoreFlags],A
    POP AF
    ;; Also: OUT_CH_2 (SPECROM)
    NoKeyword:
    SET PRINT_L_MODE,[IY+Flags-ErrorNumber]
    ;; Also: OUT_CH_3 (SPECROM)
    Print:
    RST $10
    RET
.endproc
