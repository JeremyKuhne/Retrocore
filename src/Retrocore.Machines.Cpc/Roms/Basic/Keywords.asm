; retrocore: style=strict

;; The keywords, and how they are found: one list for each first letter, with the rest of the word, whose last character
;; has its highest bit set, and its token. A 0 ends a list.

.scope Keywords

;; In: A = a letter, in upper case
;; Out: DE = the keywords that start with it
;; Keeps: BC, HL, IX, IY
.proc GetForLetter
    PUSH HL
    SUB 'A'
    ADD A,A
.if MODEL != 664
    ADD A,<Table
.else
    ADD A,$1D
.endif
    LD L,A
    ADC A,>Table
    SUB L
    LD H,A
    LD E,[HL]
    INC HL
    LD D,[HL]
    POP HL
    RET
.endproc

;; Finds a token's keyword.
;; In: A = the token
;; Out: A = the first letter and HL = the rest; A = 0 and HL = the whole for an operator
;; Keeps: BC, DE
.proc GetWord
    PUSH BC
    LD C,A
    LD B,LETTERS
    LD HL,Z                             ; the last letter's come first
    NextLetter:
    CALL FindToken
    JR C,IsFound
    INC HL
    DJNZ NextLetter
    LD HL,Operators
    CALL FindToken
.if MODEL = 464
    JR NC,RaiseSyntaxError
.else
    JP NC,Errors::RaiseSyntaxError
.endif
    LD B,$C0                            ; @ and $C0 make 0
    IsFound:
    LD A,B
    ADD A,'@'
    POP BC
    RET
.if MODEL = 464
    RaiseSyntaxError:
    CALL Hooks::UnknownToken
    LD E,Error::SYNTAX
    JP Errors::Raise
.endif
.endproc

;; Finds a token in a list.
;; In: HL = the list; C = the token
;; Out: carry = set and HL = its word; carry = clear and HL = the list's end if it isn't there
;; Keeps: BC, DE, IX, IY
.proc FindToken
    LD A,[HL]
    OR A
    RET Z
    PUSH HL
    NextCharacter:
    LD A,[HL]
    INC HL
    RLA
    JR NC,NextCharacter
    LD A,[HL]
    INC HL
    CP C
    JR Z,IsFound
    POP AF
    JR FindToken
    IsFound:
    POP HL
    SCF
    RET
.endproc

;; Finds which word of a list a text starts with.
;; In: HL = the text; DE = the list
;; Out: carry set, HL = the text after the word and DE = where its token is; or clear, HL = the text and DE = the list's
;;   end
;; Keeps: B, IX, IY
.proc FindWord
    LD A,[DE]
    OR A
    RET Z
    PUSH HL
    NextCharacter:
    LD A,[DE]
    INC DE
    CP Ascii::HT                        ; spaces can be here in the text
    JR Z,SkipSpaces
    CP ' '
    JR NZ,Compare
    SkipSpaces:
    CALL Statements::SkipBlanks
    JR NextCharacter
    Compare:
    LD C,A
    LD A,[HL]
    INC HL
    CALL Helpers::ToUpper
    XOR C                               ; 0 if it is the same, and $80 if it is the word's last character as well
    JR Z,NextCharacter
    AND $7F
    JR Z,IsFound
    DEC DE
    SkipWord:
    LD A,[DE]
    INC DE
    RLA
    JR NC,SkipWord
    INC DE
    POP HL
    JR FindWord
    IsFound:
    POP AF
    SCF
    RET
.endproc

;; The lists of the keywords for the letters from A to Z.
Table:
    .word A
    .word B
    .word C
    .word D
    .word E
    .word F
    .word G
    .word H
    .word I
    .word J
    .word K
    .word L
    .word M
    .word N
    .word O
    .word P
    .word Q
    .word R
    .word S
    .word T
    .word U
    .word V
    .word W
    .word X
    .word Y
    .word Z

;; The keywords with Z.
Z:
    .byte "ON", 'E'|$80, Token::ZONE
    .byte 0

;; The keywords with Y.
Y:
    .byte "PO", 'S'|$80, Function::YPOS
    .byte 0

;; The keywords with X.
X:
    .byte "PO", 'S'|$80, Function::XPOS
    .byte "O", 'R'|$80, Token::XOR
    .byte 0

;; The keywords with W.
W:
    .byte "RIT", 'E'|$80, Token::WRITE
    .byte "INDO", 'W'|$80, Token::WINDOW
    .byte "IDT", 'H'|$80, Token::WIDTH
    .byte "HIL", 'E'|$80, Token::WHILE
    .byte "EN", 'D'|$80, Token::WEND
    .byte "AI", 'T'|$80, Token::WAIT
    .byte 0

;; The keywords with V.
V:
    .byte "PO", 'S'|$80, Function::VPOS
    .byte "A", 'L'|$80, Function::VAL
    .byte 0

;; The keywords with U.
U:
    .byte "SIN", 'G'|$80, Token::USING
    .byte "PPER", '$'|$80, Function::UPPER
    .byte "N", 'T'|$80, Function::UNT
    .byte 0

;; The keywords with T.
T:
    .byte "RO", 'N'|$80, Token::TRON
    .byte "ROF", 'F'|$80, Token::TROFF
    .byte 'O'|$80, Token::TO
    .byte "IM", 'E'|$80, Function::TIME
    .byte "HE", 'N'|$80, Token::THEN
    .byte "EST", 'R'|$80, Function::TESTR
    .byte "ES", 'T'|$80, Function::TEST
    .byte "A", 'N'|$80, Function::TAN
    .byte "AGOF", 'F'|$80, Token::TAGOFF
    .byte "A", 'G'|$80, Token::TAG
    .byte "A", 'B'|$80, Token::TAB
    .byte 0

;; The keywords with S.
S:
    .byte "YMBO", 'L'|$80, Token::SYMBOL
    .byte "WA", 'P'|$80, Token::SWAP
    .byte "TRING", '$'|$80, Function::STRING
    .byte "TR", '$'|$80, Function::STR
    .byte "TO", 'P'|$80, Token::STOP
    .byte "TE", 'P'|$80, Token::STEP
    .byte "Q", 'R'|$80, Function::SQR
    .byte 'Q'|$80, Function::SQ
    .byte "PEE", 'D'|$80, Token::SPEED
    .byte "P", 'C'|$80, Token::SPC
    .byte "PACE", '$'|$80, Function::SPACE
    .byte "OUN", 'D'|$80, Token::SOUND
    .byte "I", 'N'|$80, Function::SIN
    .byte "G", 'N'|$80, Function::SGN
    .byte "AV", 'E'|$80, Token::SAVE
    .byte 0

;; The keywords with R.
R:
    .byte "U", 'N'|$80, Token::RUN
    .byte "OUN", 'D'|$80, Function::ROUND
    .byte "N", 'D'|$80, Function::RND
    .byte "IGHT", '$'|$80, Function::RIGHT
    .byte "ETUR", 'N'|$80, Token::RETURN
    .byte "ESUM", 'E'|$80, Token::RESUME
    .byte "ESTOR", 'E'|$80, Token::RESTORE
    .byte "ENU", 'M'|$80, Token::RENUM
    .byte "EMAI", 'N'|$80, Function::REMAIN
    .byte "E", 'M'|$80, Token::REM
    .byte "ELEAS", 'E'|$80, Token::RELEASE
    .byte "EA", 'D'|$80, Token::READ
    .byte "ANDOMIZ", 'E'|$80, Token::RANDOMIZE
    .byte "A", 'D'|$80, Token::RAD
    .byte 0

;; The keywords with Q.
Q:
    .byte 0

;; The keywords with P.
P:
    .byte "RIN", 'T'|$80, Token::PRINT
    .byte "O", 'S'|$80, Function::POS
    .byte "OK", 'E'|$80, Token::POKE
    .byte "LOT", 'R'|$80, Token::PLOTR
    .byte "LO", 'T'|$80, Token::PLOT
    .byte 'I'|$80, Function::PI
    .byte "E", 'N'|$80, Token::PEN
    .byte "EE", 'K'|$80, Function::PEEK
    .byte "APE", 'R'|$80, Token::PAPER
    .byte 0

;; The keywords with O.
O:
    .byte "U", 'T'|$80, Token::OUT
    .byte "RIGI", 'N'|$80, Token::ORIGIN
    .byte 'R'|$80, Token::OR
    .byte "PENOU", 'T'|$80, Token::OPENOUT
    .byte "PENI", 'N'|$80, Token::OPENIN
    .byte "N S", 'Q'|$80, Token::ON_SQ
    .byte "N ERROR GO", Ascii::HT, "TO ", '0'|$80, Token::ON_ERROR_GO_TO_0
    .byte "N BREA", 'K'|$80, Token::ON_BREAK
    .byte 'N'|$80, Token::ON
    .byte 0

;; The keywords with N.
N:
    .byte "O", 'T'|$80, Token::NOT
    .byte "E", 'W'|$80, Token::NEW
    .byte "EX", 'T'|$80, Token::NEXT
    .byte 0

;; The keywords with M.
M:
    .byte "OVE", 'R'|$80, Token::MOVER
    .byte "OV", 'E'|$80, Token::MOVE
    .byte "OD", 'E'|$80, Token::MODE
    .byte "O", 'D'|$80, Token::MOD
    .byte "I", 'N'|$80, Function::MIN
    .byte "ID", '$'|$80, Token::MID
    .byte "ERG", 'E'|$80, Token::MERGE
    .byte "EMOR", 'Y'|$80, Token::MEMORY
    .byte "A", 'X'|$80, Function::MAX
.if MODEL != 464
    .byte "AS", 'K'|$80, Token::MASK
.endif
    .byte 0

;; The keywords with L.
L:
    .byte "OWER", '$'|$80, Function::LOWER
    .byte "OG1", '0'|$80, Function::LOG10
    .byte "O", 'G'|$80, Function::LOG
    .byte "OCAT", 'E'|$80, Token::LOCATE
    .byte "OA", 'D'|$80, Token::LOAD
    .byte "IS", 'T'|$80, Token::LIST
    .byte "IN", 'E'|$80, Token::LINE
    .byte "E", 'T'|$80, Token::LET
    .byte "E", 'N'|$80, Function::LEN
    .byte "EFT", '$'|$80, Function::LEFT
    .byte 0

;; The keywords with K.
K:
    .byte "E", 'Y'|$80, Token::KEY
    .byte 0

;; The keywords with J.
J:
    .byte "O", 'Y'|$80, Function::JOY
    .byte 0

;; The keywords with I.
I:
    .byte "N", 'T'|$80, Function::INT
    .byte "NST", 'R'|$80, Function::INSTR
    .byte "NPU", 'T'|$80, Token::INPUT
    .byte "N", 'P'|$80, Function::INP
    .byte "NKEY", '$'|$80, Function::INKEY_CHARACTER
    .byte "NKE", 'Y'|$80, Function::INKEY
    .byte "N", 'K'|$80, Token::INK
    .byte 'F'|$80, Token::IF
    .byte 0

;; The keywords with H.
H:
    .byte "IME", 'M'|$80, Function::HIMEM
    .byte "EX", '$'|$80, Function::HEX
    .byte 0

;; The keywords with G.
G:
.if MODEL != 464
    .byte "RAPHIC", 'S'|$80, Token::GRAPHICS
.endif
    .byte "O", Ascii::HT, "T", 'O'|$80, Token::GO_TO
    .byte "O", Ascii::HT, "SU", 'B'|$80, Token::GO_SUB
    .byte 0

;; The keywords with F.
F:
    .byte "R", 'E'|$80, Function::FRE
.if MODEL != 464
    .byte "RAM", 'E'|$80, Token::FRAME
.endif
    .byte "O", 'R'|$80, Token::FOR
    .byte 'N'|$80, Token::FN
    .byte "I", 'X'|$80, Function::FIX
.if MODEL != 464
    .byte "IL", 'L'|$80, Token::FILL
.endif
    .byte 0

;; The keywords with E.
E:
    .byte "X", 'P'|$80, Function::EXP
    .byte "VER", 'Y'|$80, Token::EVERY
    .byte "RRO", 'R'|$80, Token::ERROR
    .byte "R", 'R'|$80, Function::ERR
    .byte "R", 'L'|$80, Token::ERL
    .byte "RAS", 'E'|$80, Token::ERASE
    .byte "O", 'F'|$80, Function::EOF
    .byte "N", 'V'|$80, Token::ENV
    .byte "N", 'T'|$80, Token::ENT
    .byte "N", 'D'|$80, Token::END
    .byte "LS", 'E'|$80, Token::ELSE
    .byte 'I'|$80, Token::EI
    .byte "DI", 'T'|$80, Token::EDIT
    .byte 0

;; The keywords with D.
D:
    .byte "RAW", 'R'|$80, Token::DRAWR
    .byte "RA", 'W'|$80, Token::DRAW
    .byte "I", 'M'|$80, Token::DIM
    .byte 'I'|$80, Token::DI
.if MODEL != 464
    .byte "ER", 'R'|$80, Function::DERR
.endif
    .byte "ELET", 'E'|$80, Token::DELETE
    .byte "E", 'G'|$80, Token::DEG
    .byte "EFST", 'R'|$80, Token::DEFSTR
    .byte "EFREA", 'L'|$80, Token::DEFREAL
    .byte "EFIN", 'T'|$80, Token::DEFINT
    .byte "E", 'F'|$80, Token::DEF
    .byte "EC", '$'|$80, Function::DEC
    .byte "AT", 'A'|$80, Token::DATA
    .byte 0

;; The keywords with C.
C:
.if MODEL = 464
    .byte "REA", 'L'|$80, Function::CREAL
    .byte "O", 'S'|$80, Function::COS
.else
    .byte "URSO", 'R'|$80, Token::CURSOR
    .byte "REA", 'L'|$80, Function::CREAL
    .byte "O", 'S'|$80, Function::COS
    .byte "OPYCHR", '$'|$80, Function::COPYCHR
.endif
    .byte "ON", 'T'|$80, Token::CONT
    .byte "L", 'S'|$80, Token::CLS
    .byte "LOSEOU", 'T'|$80, Token::CLOSEOUT
    .byte "LOSEI", 'N'|$80, Token::CLOSEIN
    .byte "L", 'G'|$80, Token::CLG
    .byte "LEA", 'R'|$80, Token::CLEAR
    .byte "IN", 'T'|$80, Function::CINT
    .byte "HR", '$'|$80, Function::CHR
    .byte "HAI", 'N'|$80, Token::CHAIN
    .byte "A", 'T'|$80, Token::CAT
    .byte "AL", 'L'|$80, Token::CALL
    .byte 0

;; The keywords with B.
B:
    .byte "ORDE", 'R'|$80, Token::BORDER
    .byte "IN", '$'|$80, Function::BIN
    .byte 0

;; The keywords with A.
A:
    .byte "UT", 'O'|$80, Token::AUTO
    .byte "T", 'N'|$80, Function::ATN
    .byte "S", 'C'|$80, Function::ASC
    .byte "N", 'D'|$80, Token::AND
    .byte "FTE", 'R'|$80, Token::AFTER
    .byte "B", 'S'|$80, Function::ABS
    .byte 0

;; The operators and other signs. A tab stands for spaces that can be left out.
Operators:
    .byte '^'|$80, Token::POWER
    .byte $5C|$80, Token::INTEGER_DIVIDE
    .byte '>', Ascii::HT, '='|$80, Token::GREATER_OR_EQUAL
    .byte '=', ' ', '>'|$80, Token::GREATER_OR_EQUAL
    .byte '>'|$80, Token::GREATER
.if MODEL = 464
    .byte '='|$80, Token::EQUAL
.endif
    .byte '<', Ascii::HT, '>'|$80, Token::NOT_EQUAL
    .byte '<', Ascii::HT, '='|$80, Token::LESS_OR_EQUAL
    .byte '=', ' ', '<'|$80, Token::LESS_OR_EQUAL
.if MODEL != 464
    .byte '='|$80, Token::EQUAL
.endif
    .byte '<'|$80, Token::LESS
    .byte '/'|$80, Token::DIVIDE
    .byte ':'|$80, Token::END_OF_STATEMENT
    .byte '*'|$80, Token::TIMES
    .byte '-'|$80, Token::MINUS
    .byte '+'|$80, Token::PLUS
    .byte $27|$80, Token::APOSTROPHE
    .byte 0

.endscope
