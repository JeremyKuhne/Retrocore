; retrocore: style=strict

;; The words of BASIC, and the character that each key gives.

;; A word of <TokenWords>, whose last character has bit 7 set.
;; Parameters: text = the word
.macro Word text
    .repeat .strlen(text) - 1, index
        .byte .strat(text, index)
    .endrepeat
    .byte .strat(text, .strlen(text) - 1) | LAST_CHARACTER
.endmacro

;; The words of the tokens from <Token::RND> on, in their order. <PrintToken> finds them, after the first byte.
TokenWords:
    .byte '?' | LAST_CHARACTER          ; a table starts with the end of a word
    Word "RND"
    Word "INKEY$"
    Word "PI"
    Word "FN"
    Word "POINT"
    Word "SCREEN$"
    Word "ATTR"
    Word "AT"
    Word "TAB"
    Word "VAL$"
    Word "CODE"
    Word "VAL"
    Word "LEN"
    Word "SIN"
    Word "COS"
    Word "TAN"
    Word "ASN"
    Word "ACS"
    Word "ATN"
    Word "LN"
    Word "EXP"
    Word "INT"
    Word "SQR"
    Word "SGN"
    Word "ABS"
    Word "PEEK"
    Word "IN"
    Word "USR"
    Word "STR$"
    Word "CHR$"
    Word "NOT"
    Word "BIN"
    Word "OR"
    Word "AND"
    Word "<="
    Word ">="
    Word "<>"
    Word "LINE"
    Word "THEN"
    Word "TO"
    Word "STEP"
    Word "DEF FN"
    Word "CAT"
    Word "FORMAT"
    Word "MOVE"
    Word "ERASE"
    Word "OPEN #"
    Word "CLOSE #"
    Word "MERGE"
    Word "VERIFY"
    Word "BEEP"
    Word "CIRCLE"
    Word "INK"
    Word "PAPER"
    Word "FLASH"
    Word "BRIGHT"
    Word "INVERSE"
    Word "OVER"
    Word "OUT"
    Word "LPRINT"
    Word "LLIST"
    Word "STOP"
    Word "READ"
    Word "DATA"
    Word "RESTORE"
    Word "NEW"
    Word "BORDER"
    Word "CONTINUE"
    Word "DIM"
    Word "REM"
    Word "FOR"
    Word "GO TO"
    Word "GO SUB"
    Word "INPUT"
    Word "LOAD"
    Word "LIST"
    Word "LET"
    Word "PAUSE"
    Word "NEXT"
    Word "POKE"
    Word "PRINT"
    Word "PLOT"
    Word "RUN"
    Word "SAVE"
    Word "RANDOMIZE"
    Word "IF"
    Word "CLS"
    Word "DRAW"
    Word "CLEAR"
    Word "RETURN"
    Word "COPY"

;; The character of each key, by its number from <ScanKeys>: a letter as a capital.
KeyCharacters:
    .byte 'B'
    .byte 'H'
    .byte 'Y'
    .byte '6'
    .byte '5'
    .byte 'T'
    .byte 'G'
    .byte 'V'
    .byte 'N'
    .byte 'J'
    .byte 'U'
    .byte '7'
    .byte '4'
    .byte 'R'
    .byte 'F'
    .byte 'C'
    .byte 'M'
    .byte 'K'
    .byte 'I'
    .byte '8'
    .byte '3'
    .byte 'E'
    .byte 'D'
    .byte 'X'
    .byte Key::EXTENDED                 ; SYMBOL SHIFT, with CAPS SHIFT
    .byte 'L'
    .byte 'O'
    .byte '9'
    .byte '2'
    .byte 'W'
    .byte 'S'
    .byte 'Z'
    .byte ' '
    .byte Key::ENTER
    .byte 'P'
    .byte '0'
    .byte '1'
    .byte 'Q'
    .byte 'A'

;; The letters' characters after the extended mode's key.
ExtendedLetters:
    .byte Token::READ                   ; A
    .byte Token::BIN                    ; B
    .byte Token::LPRINT                 ; C
    .byte Token::DATA                   ; D
    .byte Token::TAN                    ; E
    .byte Token::SGN                    ; F
    .byte Token::ABS                    ; G
    .byte Token::SQR                    ; H
    .byte Token::CODE                   ; I
    .byte Token::VAL                    ; J
    .byte Token::LEN                    ; K
    .byte Token::USR                    ; L
    .byte Token::PI                     ; M
    .byte Token::INKEY_STRING           ; N
    .byte Token::PEEK                   ; O
    .byte Token::TAB                    ; P
    .byte Token::SIN                    ; Q
    .byte Token::INT                    ; R
    .byte Token::RESTORE                ; S
    .byte Token::RND                    ; T
    .byte Token::CHR_STRING             ; U
    .byte Token::LLIST                  ; V
    .byte Token::COS                    ; W
    .byte Token::EXP                    ; X
    .byte Token::STR_STRING             ; Y
    .byte Token::LN                     ; Z

;; The letters' characters in the extended mode, with a shift key.
ExtendedShiftLetters:
    .byte '~'                           ; A
    .byte Token::BRIGHT                 ; B
    .byte Token::PAPER                  ; C
    .byte $5C                           ; D, a backslash
    .byte Token::ATN                    ; E
    .byte '{'                           ; F
    .byte '}'                           ; G
    .byte Token::CIRCLE                 ; H
    .byte Token::IN                     ; I
    .byte Token::VAL_STRING             ; J
    .byte Token::SCREEN_STRING          ; K
    .byte Token::ATTR                   ; L
    .byte Token::INVERSE                ; M
    .byte Token::OVER                   ; N
    .byte Token::OUT                    ; O
    .byte $7F                           ; P, the copyright sign
    .byte Token::ASN                    ; Q
    .byte Token::VERIFY                 ; R
    .byte '|'                           ; S
    .byte Token::MERGE                  ; T
    .byte ']'                           ; U
    .byte Token::FLASH                  ; V
    .byte Token::ACS                    ; W
    .byte Token::INK                    ; X
    .byte '['                           ; Y
    .byte Token::BEEP                   ; Z

;; The digits' keys' codes with CAPS SHIFT.
ShiftDigits:
    .byte Key::DELETE                   ; 0
    .byte Key::EDIT                     ; 1
    .byte Key::CAPS_LOCK                ; 2
    .byte Key::TRUE_VIDEO               ; 3
    .byte Key::INVERSE_VIDEO            ; 4
    .byte Key::LEFT                     ; 5
    .byte Key::DOWN                     ; 6
    .byte Key::UP                       ; 7
    .byte Key::RIGHT                    ; 8
    .byte Key::GRAPHICS                 ; 9

;; The letters' characters with SYMBOL SHIFT.
SymbolLetters:
    .byte Token::STOP                   ; A
    .byte '*'                           ; B
    .byte '?'                           ; C
    .byte Token::STEP                   ; D
    .byte Token::GREATER_EQUAL          ; E
    .byte Token::TO                     ; F
    .byte Token::THEN                   ; G
    .byte '^'                           ; H
    .byte Token::AT                     ; I
    .byte '-'                           ; J
    .byte '+'                           ; K
    .byte '='                           ; L
    .byte '.'                           ; M
    .byte ','                           ; N
    .byte ';'                           ; O
    .byte '"'                           ; P
    .byte Token::LESS_EQUAL             ; Q
    .byte '<'                           ; R
    .byte Token::NOT                    ; S
    .byte '>'                           ; T
    .byte Token::OR                     ; U
    .byte '/'                           ; V
    .byte Token::NOT_EQUAL              ; W
    .byte '`'                           ; X, a pound sign
    .byte Token::AND                    ; Y
    .byte ':'                           ; Z

;; The digits' characters in the extended mode, with SYMBOL SHIFT.
ExtendedSymbolDigits:
    .byte Token::FORMAT                 ; 0
    .byte Token::DEF_FN                 ; 1
    .byte Token::FN                     ; 2
    .byte Token::LINE                   ; 3
    .byte Token::OPEN                   ; 4
    .byte Token::CLOSE                  ; 5
    .byte Token::MOVE                   ; 6
    .byte Token::ERASE                  ; 7
    .byte Token::POINT                  ; 8
    .byte Token::CAT                    ; 9
