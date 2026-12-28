; retrocore: style=strict

;; The characters of the keys.

;; The characters of the keys, by their number less 1.
PlainKeys:
    .byte 'Z'                           ; Z
    .byte 'X'                           ; X
    .byte 'C'                           ; C
    .byte 'V'                           ; V
    .byte 'A'                           ; A
    .byte 'S'                           ; S
    .byte 'D'                           ; D
    .byte 'F'                           ; F
    .byte 'G'                           ; G
    .byte 'Q'                           ; Q
    .byte 'W'                           ; W
    .byte 'E'                           ; E
    .byte 'R'                           ; R
    .byte 'T'                           ; T
    .byte '1'                           ; 1
    .byte '2'                           ; 2
    .byte '3'                           ; 3
    .byte '4'                           ; 4
    .byte '5'                           ; 5
    .byte '0'                           ; 0
    .byte '9'                           ; 9
    .byte '8'                           ; 8
    .byte '7'                           ; 7
    .byte '6'                           ; 6
    .byte 'P'                           ; P
    .byte 'O'                           ; O
    .byte 'I'                           ; I
    .byte 'U'                           ; U
    .byte 'Y'                           ; Y
    .byte NEWLINE                       ; NEWLINE
    .byte 'L'                           ; L
    .byte 'K'                           ; K
    .byte 'J'                           ; J
    .byte 'H'                           ; H
    .byte ' '                           ; SPACE
    .byte '.'                           ; .
    .byte 'M'                           ; M
    .byte 'N'                           ; N
    .byte 'B'                           ; B

;; The characters of the keys with SHIFT. Those without one of their own have a graphic.
ShiftedKeys:
    .byte ':'                           ; Z
    .byte Token::SEMICOLON              ; X
    .byte '?'                           ; C
    .byte Token::DIVIDE                 ; V
    .byte $09                           ; A
    .byte $08                           ; S
    .byte $06                           ; D
    .byte $07                           ; F
    .byte $0B                           ; G
    .byte $02                           ; Q
    .byte $03                           ; W
    .byte $04                           ; E
    .byte $05                           ; R
    .byte $0A                           ; T
    .byte Token::NOT                    ; 1
    .byte Token::AND                    ; 2
    .byte Token::THEN                   ; 3
    .byte Token::TO                     ; 4
    .byte Key::LEFT                     ; 5
    .byte Key::RUBOUT                   ; 0
    .byte Key::HOME                     ; 9
    .byte Key::RIGHT                    ; 8
    .byte Key::UP                       ; 7
    .byte Key::DOWN                     ; 6
    .byte Token::TIMES                  ; P
    .byte Token::CLOSE_BRACKET          ; O
    .byte Token::OPEN_BRACKET           ; I
    .byte '$'                           ; U
    .byte '"'                           ; Y
    .byte Key::EDIT                     ; NEWLINE
    .byte Token::EQUAL                  ; L
    .byte Token::PLUS                   ; K
    .byte Token::MINUS                  ; J
    .byte Token::POWER                  ; H
    .byte POUND                         ; SPACE
    .byte Token::COMMA                  ; .
    .byte Token::GREATER                ; M
    .byte Token::LESS                   ; N
    .byte Token::OR                     ; B
