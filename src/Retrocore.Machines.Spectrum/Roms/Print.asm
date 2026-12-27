; retrocore: style=strict

;; Printing: a character in its place on the screen or in the printer's line, and the codes that move that place or
;; change the colors.
;;
;; A place is kept as a line and a column that count down, in B and C: B is 24 less the line, and C is 33 less the
;; column. With it goes the address of the character's top row, in HL. A C of 1 is past the last column: the next
;; character starts a line, or scrolls.

;; Prints a character, or acts on a control code: the output routine of the screen's and the printer's channels.
;; In: A = the character
;; Also: PRINT_OUT (SPECROM)
.proc PrintCharacter
    CALL GetPlace
    CP ' '
    JP NC,PrintAndStore
    CP Control::COMMA
    JR C,PrintQuestionMark
    CP Control::TAB+1
    JR NC,PrintQuestionMark
    LD HL,ControlOffsets-Control::COMMA
    LD E,A
    LD D,0
    ADD HL,DE
    LD E,[HL]
    ADD HL,DE
    PUSH HL                             ; the routine
    JP GetPlace
.endproc

;; The control codes' routines, from <Control::COMMA> to <Control::TAB>, each as the distance to it from here.
ControlOffsets:
    .byte PrintComma - *                ; Control::COMMA
    .byte PrintQuestionMark - *         ; EDIT's code
    .byte MoveLeft - *                  ; Control::LEFT
    .byte MoveRight - *                 ; Control::RIGHT
    .byte PrintQuestionMark - *         ; down
    .byte PrintQuestionMark - *         ; up
    .byte PrintQuestionMark - *         ; DELETE's code
    .byte PrintNewLine - *              ; Control::ENTER
    .byte PrintQuestionMark - *         ; Control::NUMBER
    .byte PrintQuestionMark - *         ; GRAPHICS's code
    .byte TakeOneOperand - *            ; Control::INK
    .byte TakeOneOperand - *            ; Control::PAPER
    .byte TakeOneOperand - *            ; Control::FLASH
    .byte TakeOneOperand - *            ; Control::BRIGHT
    .byte TakeOneOperand - *            ; Control::INVERSE
    .byte TakeOneOperand - *            ; Control::OVER
    .byte TakeTwoOperands - *           ; Control::AT
    .byte TakeTwoOperands - *           ; Control::TAB

;; Goes back a column, and from the first to the last of the line above.
;;
;; It means to stop at the top left, but the test is one line off: it stops at the start of the second line, and from
;; the top left it goes on to the line above, which isn't there.
;; In: B, C, HL = the place
;; Also: PO_BACK_1 (SPECROM)
.proc MoveLeft
    INC C
    LD A,COLUMN_0+1
    CP C
    JR NZ,Store
    BIT TO_PRINTER,[IY+Flags-ErrorNumber] ; the printer has one line
    JR NZ,AtStart
    INC B
    LD C,2
    LD A,LINE_0
    CP B
    JR NZ,Store                         ; LINE_0+1 would be right
    DEC B
    ;; Also: PO_BACK_2 (SPECROM)
    AtStart:
    LD C,COLUMN_0
    ;; Also: PO_BACK_3 (SPECROM)
    Store:
    JP SetPlace
.endproc

;; Is meant to go on a column, by printing a space with OVER. But nothing keeps the new place, as <StorePlace> would, so
;; all it does is give the square its colors.
;; Also: PO_RIGHT (SPECROM)
.proc MoveRight
    LD A,[PrintFlags]
    PUSH AF
    LD [IY+PrintFlags-ErrorNumber],1<<OVER_TEMPORARY
    LD A,' '
    CALL PrintFromFont
    POP AF
    LD [PrintFlags],A
    RET
.endproc

;; Goes to the next line, or prints the printer's line.
;; In: B, C, HL = the place
;; Also: PO_ENTER (SPECROM)
.proc PrintNewLine
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JP NZ,PrintBuffer
    LD C,COLUMN_0
    CALL CheckScroll                    ; which can scroll
    DEC B
    JP SetPlace
.endproc

;; Goes to column 0 or 16, with spaces.
;; Also: PO_COMMA (SPECROM)
.proc PrintComma
    CALL GetPlace
    LD A,C
    DEC A
    DEC A
    AND 16
    JR PrintTab::ToColumn
.endproc

;; Prints a question mark for a code that means nothing.
;; Also: PO_QUEST (SPECROM)
.proc PrintQuestionMark
    LD A,'?'
    JR PrintAndStore
.endproc

;; The output routine for the first operand of `AT` or `TAB`: keeps it, and has the next character come to
;; <OperandsDone>.
;; In: A = the operand
;; Also: PO_TV_2 (SPECROM)
.proc TakeSecondOperand
    LD DE,OperandsDone
    LD [ControlCode+1],A
    JR SetOutputRoutine
.endproc

;; Has the next two characters taken as the operands of `AT` or `TAB`.
;; In: A = the control code
;; Also: PO_2_OPER (SPECROM)
.proc TakeTwoOperands
    LD DE,TakeSecondOperand
    JR TakeOneOperand::StoreCode
.endproc

;; Has the next character taken as a color code's operand.
;; In: A = the control code
;; Also: PO_1_OPER (SPECROM)
.proc TakeOneOperand
    LD DE,OperandsDone
    ;; Also: PO_TV_1 (SPECROM)
    StoreCode:
    LD [ControlCode],A
.endproc

;; Changes the current channel's output routine.
;; In: DE = the routine
;; Keeps: AF, BC, DE
;; Also: PO_CHANGE (SPECROM)
.proc SetOutputRoutine
    LD HL,[CurrentChannel]
    LD [HL],E
    INC HL
    LD [HL],D
    RET
.endproc

;; The output routine for a code's last operand: does what the code says.
;; In: A = the operand
;; Errors: Integer out of range, Out of screen, Invalid colour
;; Also: PO_CONT (SPECROM)
.proc OperandsDone
    LD DE,PrintCharacter
    CALL SetOutputRoutine
    LD HL,[ControlCode]                 ; L = the code; H = the operand before
    LD D,A
    LD A,L
    CP Control::AT
    JP C,SetTemporaryColor              ; a color
    JR NZ,PrintTab

    ; AT: the line in B, the column in C.
    LD B,H
    LD C,D
    LD A,31
    SUB C
    JR C,BadLine
    ADD A,2
    LD C,A
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR NZ,Store
    LD A,22
    SUB B
    ;; Also: PO_AT_ERR (SPECROM)
    BadLine:
    JP C,GetWord::OutOfRange
    INC A
    LD B,A
    INC B
    BIT LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    JP NZ,CheckScroll                   ; the lower part, which can grow
    CP [IY+LowerLines-ErrorNumber]
    JP C,CheckScroll::OutOfScreen
    ;; Also: PO_AT_SET (SPECROM)
    Store:
    JP SetPlace
.endproc

;; Goes to a column with spaces, on the next line if this one is past it.
;; In: H = the column, of which only the remainder of a division by 32 counts
;; Also: PO_TAB (SPECROM)
.proc PrintTab
    LD A,H
    ;; Goes to the column in A.
    ;; Also: PO_FILL (SPECROM)
    ToColumn:
    CALL GetPlace
    ADD A,C
    DEC A
    AND COLUMNS-1
    RET Z                               ; it is there
    LD D,A
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber] ; the first space needs none before it
    ;; Also: PO_SPACE (SPECROM)
    NextSpace:
    LD A,' '
    CALL PrintToken::PrintKeeping
    DEC D
    JR NZ,NextSpace
    RET
.endproc

;; Prints a character that isn't a control code, and keeps the new place.
;; In: A = the character; B, C, HL = the place
;; Also: PO_ABLE (SPECROM)
.proc PrintAndStore
    CALL PrintAny
.endproc

;; Keeps the place where printing goes on: the printer's, or the upper or the lower part of the screen's.
;; In: B, C, HL = the place
;; Keeps: A, BC, DE, HL
;; Also: PO_STORE (SPECROM)
.proc StorePlace
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR NZ,Printer
    BIT LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    JR NZ,Lower
    LD [PrintColumn],BC
    LD [PrintAddress],HL
    RET
    ;; Also: PO_ST_E (SPECROM)
    Lower:
    LD [LowerPrintColumn],BC
    LD [EditColumn],BC
    LD [LowerPrintAddress],HL
    RET
    ;; Also: PO_ST_PR (SPECROM)
    Printer:
    LD [IY+PrinterColumn-ErrorNumber],C
    LD [PrinterAddress],HL
    RET
.endproc

;; Gets the place where printing goes on.
;; Out: B, C, HL = the place; for the printer B is not set
;; Also: PO_FETCH (SPECROM)
.proc GetPlace
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR NZ,Printer
    LD BC,[PrintColumn]
    LD HL,[PrintAddress]
    BIT LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    RET Z
    LD BC,[LowerPrintColumn]
    LD HL,[LowerPrintAddress]
    RET
    ;; Also: PO_F_PR (SPECROM)
    Printer:
    LD C,[IY+PrinterColumn-ErrorNumber]
    LD HL,[PrinterAddress]
    RET
.endproc

;; Prints a character, a block, one of the user's characters or a token.
;; In: A = its code; B, C, HL = the place
;; Out: B, C, HL = the place after it
;; Also: PO_ANY (SPECROM)
.proc PrintAny
    CP FIRST_BLOCK
    JR C,PrintFromFont
    CP FIRST_USER_GRAPHIC
    JR NC,PrintTokenOrUser

    ; The code's four low bits are a block's four squares. Its rows are made in the calculator's memory.
    LD B,A
    CALL MakeBlock
    CALL GetPlace
    LD DE,CalculatorCells
    JR PrintRows
.endproc

;; Makes a block's eight rows, the upper four first.
;; In: B = its code
;; Out: CalculatorCells = the rows; HL = after them
;; Also: PO_GR_1 (SPECROM)
.proc MakeBlock
    LD HL,CalculatorCells
    CALL MakeHalf
    ;; Also: PO_GR_2 (SPECROM)
    MakeHalf:
    RR B                                ; bit 0 or 2 is the right square
    SBC A,A
    AND $0F
    LD C,A
    RR B                                ; bit 1 or 3 is the left square
    SBC A,A
    AND $F0
    OR C
    LD C,4
    ;; Also: PO_GR_3 (SPECROM)
    NextRow:
    LD [HL],A
    INC HL
    DEC C
    JR NZ,NextRow
    RET
.endproc

;; Prints a token, or one of the user's characters.
;; In: A = its code; B, C, HL = the place
;; Also: PO_T_UDG (SPECROM)
.proc PrintTokenOrUser
    .if MODEL = MODEL_48K
    SUB Token::RND
    JR NC,Token
    .else
    JP PrintNewToken                    ; it can be one of the 128's new words
    NOP                                 ; not used
    .endif
    ;; Prints a user's character, whose code less <Token::RND> is in A.
    User:
    ADD A,Token::RND-FIRST_USER_GRAPHIC
    PUSH BC
    LD BC,[UserGraphics]
    JR PrintFromFont::FromSet
    ;; Also: PO_T (SPECROM)
    Token:
    CALL PrintToken
    JP GetPlace                         ; as printing the letters kept it
.endproc

;; Prints a character of the font.
;; In: A = its code; B, C, HL = the place
;; Out: B, C, HL = the place after it
;; Also: PO_CHAR (SPECROM)
.proc PrintFromFont
    PUSH BC
    LD BC,[FontBase]
    ;; Prints the character A of the set whose address less 256 or less 0 is in BC, with BC on the stack.
    ;; Also: PO_CHAR_2 (SPECROM)
    FromSet:
    EX DE,HL
    LD HL,Flags
    RES 0,[HL]
    CP ' '
    JR NZ,FindRows
    SET 0,[HL]                          ; a word after a space needs no other
    ;; Also: PO_CHAR_3 (SPECROM)
    FindRows:
    LD H,0
    LD L,A
    ADD HL,HL
    ADD HL,HL
    ADD HL,HL
    ADD HL,BC
    POP BC
    EX DE,HL                            ; DE = the rows
.endproc

;; Prints a character from its eight rows, on a new line if this one is full.
;; In: DE = the rows; B, C, HL = the place
;; Out: B, C, HL = the place after it
;; Also: PR_ALL (SPECROM)
.proc PrintRows
    LD A,C
    DEC A
    LD A,COLUMN_0
    JR NZ,CheckLine                     ; this line isn't full
    DEC B
    LD C,A
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR Z,CheckLine
    PUSH DE
    CALL PrintBuffer                    ; prints the line, and gives HL its start
    POP DE
    LD A,C
    ;; Also: PR_ALL_1 (SPECROM)
    CheckLine:
    CP C
    PUSH DE
    CALL Z,CheckScroll                  ; at a line's start, scrolls if need be
    POP DE
    PUSH BC
    PUSH HL

    ; B is $FF for OVER, to keep the dots that are there. C is $FF for INVERSE.
    LD A,[PrintFlags]
    LD B,$FF
    RRA
    JR C,GetInverse
    INC B
    ;; Also: PR_ALL_2 (SPECROM)
    GetInverse:
    RRA
    RRA                                 ; bit 2, INVERSE_TEMPORARY
    SBC A,A
    LD C,A
    LD A,8
    AND A
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR Z,StartRows
    SET PRINTER_USED,[IY+MoreFlags-ErrorNumber] ; the line needs printing before a stop
    SCF                                 ; the printer's rows are 32 bytes apart
    ;; Also: PR_ALL_3 (SPECROM)
    StartRows:
    EX DE,HL
    ;; Also: PR_ALL_4 (SPECROM)
    NextRow:
    EX AF,AF'
    LD A,[DE]
    AND B
    XOR [HL]
    XOR C
    LD [DE],A
    EX AF,AF'
    JR C,PrinterRow
    INC D                               ; the screen's are 256
    ;; Also: PR_ALL_5 (SPECROM)
    RowDone:
    INC HL
    DEC A
    JR NZ,NextRow
    EX DE,HL
    DEC H                               ; back in the last row
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    CALL Z,SetColor
    POP HL
    POP BC
    DEC C
    INC HL
    RET
    ;; Also: PR_ALL_6 (SPECROM)
    PrinterRow:
    EX AF,AF'
    LD A,COLUMNS
    ADD A,E
    LD E,A
    EX AF,AF'
    JR RowDone
.endproc

;; Gives a character's square its colors.
;;
;; Those that <TemporaryMask> has 1s for stay. Ink or paper 9 is black on light colors and white on dark ones.
;; In: HL = an address in the square's dots
;; Also: PO_ATTR (SPECROM)
.proc SetColor
    LD A,H                              ; the color's address is $5800 and the third of the screen, 0 to 2
    RRCA
    RRCA
    RRCA
    AND 3
    OR >Colors
    LD H,A
    LD DE,[TemporaryColors]             ; E = the colors; D = the mask
    LD A,[HL]
    XOR E
    AND D
    XOR E
    BIT PAPER9_TEMPORARY,[IY+PrintFlags-ErrorNumber]
    JR Z,TryInk
    AND $FF-PAPER_BITS
    BIT 2,A                             ; a dark ink, from 0 to 3, gets a white paper
    JR NZ,TryInk
    XOR PAPER_BITS
    ;; Also: PO_ATTR_1 (SPECROM)
    TryInk:
    BIT INK9_TEMPORARY,[IY+PrintFlags-ErrorNumber]
    JR Z,Store
    AND $FF-INK_BITS
    BIT 5,A                             ; a dark paper gets a white ink
    JR NZ,Store
    XOR INK_BITS
    ;; Also: PO_ATTR_2 (SPECROM)
    Store:
    LD [HL],A
    RET
.endproc

;; Prints a message of a table, with no spaces around it.
;; In: A = its number, from 0; DE = the table
;; Also: PO_MSG (SPECROM)
.proc PrintMessage
    PUSH HL
    LD H,0                              ; so that no space comes after it
    EX [SP],HL
    JR PrintToken::FromTable
.endproc

;; Prints a token's word, with a space before and after it where it needs them.
;; In: A = the token, less <Token::RND>
;; Also: PO_TOKENS (SPECROM)
.proc PrintToken
    LD DE,TokenWords
    PUSH AF
    ;; Prints entry A of the table at DE; the stack has A, or 0 to leave a space out.
    ;; Also: PO_TABLE (SPECROM)
    FromTable:
    CALL FindEntry
    ;; Prints the word at DE. The stack has a token's number, as above, and carry is set for no space before the word.
    Found:
    JR C,NextCharacter                  ; no space before it
    LD A,' '
    BIT NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    CALL Z,PrintKeeping
    ;; Also: PO_EACH (SPECROM)
    NextCharacter:
    LD A,[DE]
    AND LAST_CHARACTER-1
    CALL PrintKeeping
    LD A,[DE]
    INC DE
    ADD A,A                             ; bit 7 is the last character's
    JR NC,NextCharacter

    ; A = the last character, doubled. The words that end in a letter or $ get a space after them, but not RND,
    ; INKEY$ and PI, the first three.
    POP DE
    CP 2*'$'
    JR Z,TrailingSpace
    CP (2*'A')&$FF
    RET C
    ;; Also: PO_TR_SP (SPECROM)
    TrailingSpace:
    LD A,D
    CP 3
    RET C
    LD A,' '
    ;; Prints the character in A with <Restart10>, and keeps DE and the registers of the other set.
    ;; Also: PO_SAVE (SPECROM)
    PrintKeeping:
    PUSH DE
    EXX
    RST $10
    EXX
    POP DE
    RET
.endproc

;; Finds an entry in a table of texts whose last characters have bit 7 set.
;; In: A = its number, from 0; DE = the table
;; Out: DE = the entry; carry = set if it needs no space before it: it is one of the first 32, or doesn't start with a
;; letter
;; Also: PO_SEARCH (SPECROM)
.proc FindEntry
    PUSH AF
    EX DE,HL
    INC A
    ;; Also: PO_STEP (SPECROM)
    NextCharacter:
    BIT 7,[HL]
    INC HL
    JR Z,NextCharacter
    DEC A
    JR NZ,NextCharacter
    EX DE,HL
    POP AF
    CP 32
    RET C
    LD A,[DE]
    SUB 'A'
    RET
.endproc

;; Makes room for a line, by scrolling if the place is below the last one, and sets it.
;;
;; It returns to <SetPlace>, or for the printer returns at once.
;;
;; Before the upper part scrolls more than a screen, it asks `scroll?`. A listing that the editor asked for ends
;; instead, once its line has been shown.
;; In: B, C = the place
;; Errors: Out of screen, BREAK - CONT repeats
;; Also: PO_SCR (SPECROM)
.proc CheckScroll
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    RET NZ
    LD DE,SetPlace
    PUSH DE
    LD A,B
    BIT LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    JP NZ,ScrollLower
    CP [IY+LowerLines-ErrorNumber]
    JR C,OutOfScreen                    ; the lower part has grown over it
    RET NZ                              ; there is a line left
    BIT AUTOMATIC_LIST,[IY+ScreenFlags-ErrorNumber]
    JR Z,CountLine
    LD E,[IY+LoopCounter-ErrorNumber]   ; 1 while the current line hasn't been shown
    DEC E
    JR Z,Scroll
    LD A,KEYBOARD_STREAM
    CALL OpenChannel
    LD SP,[ListStack]                   ; the listing ends here
    RES AUTOMATIC_LIST,[IY+ScreenFlags-ErrorNumber]
    RET
    ;; Also: REPORT_5 (SPECROM)
    OutOfScreen:
    RST $08
    .byte ErrorCode::OUT_OF_SCREEN
    ;; Also: PO_SCR_2 (SPECROM)
    CountLine:
    DEC [IY+ScrollCount-ErrorNumber]
    JR NZ,Scroll
    LD A,LINE_0
    SUB B
    LD [ScrollCount],A                  ; it is a screen's lines more
    LD HL,[TemporaryColors]
    PUSH HL
    LD A,[PrintFlags]
    PUSH AF
    LD A,LOWER_STREAM
    CALL OpenChannel
    XOR A
    LD DE,ScrollMessage
    CALL PrintMessage
    SET CLEAR_LOWER,[IY+ScreenFlags-ErrorNumber]
    LD HL,Flags
    SET 3,[HL]
    RES 5,[HL]
    EXX
    CALL WaitForKey
    EXX
    CP ' '
    JR Z,ReportBreak
    CP Token::STOP
    JR Z,ReportBreak
    OR 'a'-'A'
    CP 'n'
    JR Z,ReportBreak
    LD A,UPPER_STREAM
    CALL OpenChannel
    POP AF
    LD [PrintFlags],A
    POP HL
    LD [TemporaryColors],HL
    ;; Also: PO_SCR_3 (SPECROM)
    Scroll:
    CALL ScrollScreen
    LD B,[IY+LowerLines-ErrorNumber]
    INC B
    LD C,COLUMN_0
    PUSH BC
    CALL GetLineAddress

    ; The colors of the upper part's last line, which were the lower part's, and those of the screen's last line trade
    ; places.
    LD A,H
    RRCA
    RRCA
    RRCA
    AND 3
    OR >Colors
    LD H,A
    LD DE,Colors+23*COLUMNS             ; the last line's colors
    LD A,[DE]
    LD C,[HL]
    LD B,COLUMNS
    EX DE,HL
    ;; Also: PO_SCR_3A (SPECROM)
    NextColor:
    LD [DE],A
    LD [HL],C
    INC DE
    INC HL
    DJNZ NextColor
    POP BC
    RET
.endproc

;; What a full screen asks.
ScrollMessage:
    .byte LAST_CHARACTER
    Word "scroll?"

;; Reports the error BREAK - CONT repeats.
.proc ReportBreak
    RST $08
    .byte ErrorCode::BREAK_CONT_REPEATS
.endproc

;; Makes room in the lower part of the screen, by scrolling it, and the upper part with it as far as it has to.
;; In: A, B = the place's line; C = its column
;; Errors: Out of screen
;; Also: PO_SCR_4 (SPECROM)
.proc ScrollLower
    CP 2
    JR C,CheckScroll::OutOfScreen
    ADD A,[IY+LowerLines-ErrorNumber]
    SUB LINE_0+1
    RET NC                              ; it is in the lower part
    NEG
    PUSH BC
    LD B,A                              ; the lines it is below it
    LD HL,[TemporaryColors]
    PUSH HL
    LD HL,[PrintFlags]
    PUSH HL
    CALL SetTemporaryColors
    LD A,B
    ;; Also: PO_SCR_4A (SPECROM)
    NextLine:
    PUSH AF
    LD HL,LowerLines
    LD B,[HL]
    LD A,B
    INC A
    LD [HL],A
    LD HL,PrintColumn+1
    CP [HL]
    JR C,Scroll                         ; the upper part's place isn't in the way
    INC [HL]                            ; it goes up a line
    LD B,LINE_0                         ; all of the screen
    ;; Also: PO_SCR_4B (SPECROM)
    Scroll:
    CALL ScrollLines
    POP AF
    DEC A
    JR NZ,NextLine
    POP HL
    LD [IY+PrintFlags-ErrorNumber],L
    POP HL
    LD [TemporaryColors],HL
    LD BC,[PrintColumn]
    RES LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber] ; the upper part's place has moved
    CALL SetPlace
    SET LOWER_SCREEN,[IY+ScreenFlags-ErrorNumber]
    POP BC
    RET
.endproc
