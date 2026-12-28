; retrocore: style=strict

;; The screen's text, and the words of BASIC in it. Lines count down from 24, and columns from 33, as <PrintColumn> has
;; them.

;; Sets the place for PRINT, from a line and a column.
;; In: B = the line; C = the column
;; Errors: Out of screen, Integer out of range, Out of memory
;; Also: PRINT_AT (ZX81ROM)
.proc SetPosition
    LD A,TEXT_LINES-1
    SUB B
    JR C,TestColumn
    ;; Does it for the line TEXT_LINES-1-A.
    ;; Also: TEST_VAL (ZX81ROM)
    SetLine:
    CP [IY+LowerLines-ErrorNumber]
    JP C,PrintOnScreen::OutOfScreen
    INC A
    LD B,A
    LD A,SCREEN_COLUMNS-1
    SUB C
    ;; Also: WRONG_VAL (ZX81ROM)
    TestColumn:
    JP C,GetWord::OutOfRange
    ADD A,2
    LD C,A
    ;; Sets the place from a line and a column that count down, for the printer or the screen.
    ;; In: B = the line; C = the column
    ;; Also: SET_FIELD (ZX81ROM)
    SetPlace:
    BIT TO_PRINTER,[IY+Flags-ErrorNumber]
    JR Z,SetScreenPosition
    LD A,<(PrinterBuffer+COLUMN_0)
    SUB C
    LD [PrinterColumn],A
    RET
.endproc

;; Sets the place on the screen, and puts spaces into the line up to it, if it ends before.
;; In: B = the line, from 24 down; C = the column, from 33 down
;; Out: HL = PrintAddress = the place
;; Errors: Out of memory
;; Also: LOC_ADDR (ZX81ROM)
.proc SetScreenPosition
    LD [PrintColumn],BC
    LD HL,[VariablesStart]
    LD D,C
    LD A,COLUMN_0+1                     ; C = the characters to the place, and one
    SUB C
    LD C,A
    LD A,NEWLINE
    INC B                               ; looks back from the last line's end
    ;; Also: LOOK_BACK (ZX81ROM)
    NextBack:
    DEC HL
    CP [HL]
    JR NZ,NextBack
    DJNZ NextBack
    INC HL
    CPIR                                ; the line's end is before the place
    DEC HL
    LD [PrintAddress],HL
    SCF
    RET PO                              ; it isn't
    DEC D
    RET Z                               ; the line is full
    PUSH BC
    CALL MakeOneSpace::MakeRoom
    POP BC
    LD B,C
    LD H,D
    LD L,E
    ;; Also: EXPAND_2 (ZX81ROM)
    NextSpace:
    LD [HL],' '
    DEC HL
    DJNZ NextSpace
    EX DE,HL
    INC HL
    LD [PrintAddress],HL
    RET
.endproc

;; Prints a word of BASIC. A space goes before an operator or a statement that starts with a letter, and after a word
;; that ends with a letter, a digit or a dollar sign, but for RND, INKEY$ and PI.
;; In: A = the token
;; Also: TOKENS (ZX81ROM)
.proc PrintToken
    PUSH AF
    CALL FindToken
    JR NC,NextCharacter
    BIT NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    JR NZ,NextCharacter
    XOR A
    RST $10
    ;; Also: ALL_CHARS (ZX81ROM)
    NextCharacter:
    LD A,[BC]
    AND $3F
    RST $10
    LD A,[BC]
    INC BC
    ADD A,A
    JR NC,NextCharacter                 ; it wasn't the last one
    POP BC
    BIT 7,B                             ; RND, INKEY$ and PI
    RET Z
    CP '$'<<1
    JR Z,Space
    CP '0'<<1
    RET C
    ;; Also: TRAIL_SP (ZX81ROM)
    Space:
    XOR A
    SET NO_LEADING_SPACE,[IY+Flags-ErrorNumber]
    JP PrintCharacter::Space
.endproc

;; Finds a token's word.
;; In: A = the token
;; Out: BC = the word; carry = set if a space goes before it: it is an operator or a statement, and starts with a letter
;; Keeps: DE, HL
;; Also: TOKEN_ADD (ZX81ROM)
.proc FindToken
    PUSH HL
    LD HL,Words
    BIT 7,A
    JR Z,TestWord
    AND $3F
    ;; Also: TEST_HIGH (ZX81ROM)
    TestWord:
    CP $43
    JR NC,Found                         ; no token: the word is a `?`
    LD B,A
    INC B
    ;; Also: WORDS (ZX81ROM)
    NextCharacter:
    BIT 7,[HL]
    INC HL
    JR Z,NextCharacter
    DJNZ NextCharacter
    BIT 6,A
    JR NZ,HaveKind
    CP Token::POWER-Token::QUOTES
    ;; Also: COMP_FLAG (ZX81ROM)
    HaveKind:
    CCF
    ;; Also: FOUND (ZX81ROM)
    Found:
    LD B,H
    LD C,L
    POP HL
    RET NC
    LD A,[BC]
    ADD A,$100-'0'                      ; carry = set for a digit or a letter
    RET
.endproc
