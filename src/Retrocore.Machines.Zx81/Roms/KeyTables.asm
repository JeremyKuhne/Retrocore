; retrocore: style=strict

;; The characters of the keys.

;; The characters of the keys, by their number from <DecodeKey> less 1.
PlainKeys:
    .byte 'Z'                       ; Z
    .byte 'X'                       ; X
    .byte 'C'                       ; C
    .byte 'V'                       ; V
    .byte 'A'                       ; A
    .byte 'S'                       ; S
    .byte 'D'                       ; D
    .byte 'F'                       ; F
    .byte 'G'                       ; G
    .byte 'Q'                       ; Q
    .byte 'W'                       ; W
    .byte 'E'                       ; E
    .byte 'R'                       ; R
    .byte 'T'                       ; T
    .byte '1'                       ; 1
    .byte '2'                       ; 2
    .byte '3'                       ; 3
    .byte '4'                       ; 4
    .byte '5'                       ; 5
    .byte '0'                       ; 0
    .byte '9'                       ; 9
    .byte '8'                       ; 8
    .byte '7'                       ; 7
    .byte '6'                       ; 6
    .byte 'P'                       ; P
    .byte 'O'                       ; O
    .byte 'I'                       ; I
    .byte 'U'                       ; U
    .byte 'Y'                       ; Y
    .byte Key::NEWLINE                  ; NEWLINE
    .byte 'L'                       ; L
    .byte 'K'                       ; K
    .byte 'J'                       ; J
    .byte 'H'                       ; H
    .byte ' '                       ; SPACE
    .byte '.'                       ; .
    .byte 'M'                       ; M
    .byte 'N'                       ; N
    .byte 'B'                       ; B

;; The characters of the keys with SHIFT.
ShiftedKeys:
    .byte ':'                       ; Z
    .byte ';'                       ; X
    .byte '?'                       ; C
    .byte '/'                       ; V
    .byte Token::STOP                   ; A
    .byte Token::LPRINT                 ; S
    .byte Token::SLOW                   ; D
    .byte Token::FAST                   ; F
    .byte Token::LLIST                  ; G
    .byte Token::QUOTES                 ; Q
    .byte Token::OR                     ; W
    .byte Token::STEP                   ; E
    .byte Token::LESS_EQUAL             ; R
    .byte Token::NOT_EQUAL              ; T
    .byte Key::EDIT                     ; 1
    .byte Token::AND                    ; 2
    .byte Token::THEN                   ; 3
    .byte Token::TO                     ; 4
    .byte Key::LEFT                     ; 5
    .byte Key::RUBOUT                   ; 0
    .byte Key::GRAPHICS                 ; 9
    .byte Key::RIGHT                    ; 8
    .byte Key::UP                       ; 7
    .byte Key::DOWN                     ; 6
    .byte '"'                       ; P
    .byte ')'                       ; O
    .byte '('                       ; I
    .byte '$'                       ; U
    .byte Token::GREATER_EQUAL          ; Y
    .byte Key::FUNCTION                 ; NEWLINE
    .byte '='                       ; L
    .byte '+'                       ; K
    .byte '-'                       ; J
    .byte Token::POWER                  ; H
    .byte POUND                         ; SPACE
    .byte ','                       ; .
    .byte '>'                       ; M
    .byte '<'                       ; N
    .byte '*'                       ; B

;; The functions, after the key FUNCTION.
FunctionKeys:
    .byte Token::LN                     ; Z
    .byte Token::EXP                    ; X
    .byte Token::AT                     ; C
    .byte Key::KL_MODE                  ; V
    .byte Token::ASN                    ; A
    .byte Token::ACS                    ; S
    .byte Token::ATN                    ; D
    .byte Token::SGN                    ; F
    .byte Token::ABS                    ; G
    .byte Token::SIN                    ; Q
    .byte Token::COS                    ; W
    .byte Token::TAN                    ; E
    .byte Token::INT                    ; R
    .byte Token::RND                    ; T
    .byte Key::KL_MODE                  ; 1
    .byte Key::KL_MODE                  ; 2
    .byte Key::KL_MODE                  ; 3
    .byte Key::KL_MODE                  ; 4
    .byte Key::KL_MODE                  ; 5
    .byte Key::KL_MODE                  ; 0
    .byte Key::KL_MODE                  ; 9
    .byte Key::KL_MODE                  ; 8
    .byte Key::KL_MODE                  ; 7
    .byte Key::KL_MODE                  ; 6
    .byte Token::TAB                    ; P
    .byte Token::PEEK                   ; O
    .byte Token::CODE                   ; I
    .byte Token::CHR                    ; U
    .byte Token::STR                    ; Y
    .byte Key::KL_MODE                  ; NEWLINE
    .byte Token::USR                    ; L
    .byte Token::LEN                    ; K
    .byte Token::VAL                    ; J
    .byte Token::SQR                    ; H
    .byte Key::KL_MODE                  ; SPACE
    .byte Key::KL_MODE                  ; .
    .byte Token::PI                     ; M
    .byte Token::NOT                    ; N
    .byte Token::INKEY                  ; B

;; The graphics of the keys with SHIFT that have a word on them, from the fifth on. The other keys give their characters
;; inverse.
GraphicKeys:
    .byte $08                           ; A
    .byte $0A                           ; S
    .byte $09                           ; D
    .byte $8A                           ; F
    .byte $89                           ; G
    .byte $81                           ; Q
    .byte $82                           ; W
    .byte $07                           ; E
    .byte $84                           ; R
    .byte $06                           ; T
    .byte $01                           ; 1
    .byte $02                           ; 2
    .byte $87                           ; 3
    .byte $04                           ; 4
    .byte $05                           ; 5
    .byte Key::RUBOUT                   ; 0
    .byte Key::KL_MODE                  ; 9
    .byte $85                           ; 8
    .byte $03                           ; 7
    .byte $83                           ; 6
    .byte '"' | INVERSE                 ; P
    .byte ')' | INVERSE                 ; O
    .byte '(' | INVERSE                 ; I
    .byte '$' | INVERSE                 ; U
    .byte $86                           ; Y
    .byte Key::KL_MODE                  ; NEWLINE
    .byte '>' | INVERSE                 ; L
    .byte '+' | INVERSE                 ; K
    .byte '-' | INVERSE                 ; J
    .byte $88                           ; H
