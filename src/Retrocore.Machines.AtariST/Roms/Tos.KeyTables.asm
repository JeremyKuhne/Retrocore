; retrocore: style=strict
;; TOS: THE KEYS' CHARACTERS
;;
;; The characters of the keys, by their numbers. Tos.asm describes the system as a whole.

;; The characters of the keys, by the keys' numbers, for the American keyboard or the British one, which has
;; one key more, number $60. 0 stands for none.
PlainKeys:
    .byte 0, ESCAPE, '1', '2', '3', '4', '5', '6' ; $00
    .byte '7', '8', '9', '0', '-', '=', BACKSPACE, $09 ; $08
    .byte 'q', 'w', 'e', 'r', 't', 'y', 'u', 'i' ; $10
    .byte 'o', 'p', '[', ']', RETURN, 0, 'a', 's' ; $18
    .byte 'd', 'f', 'g', 'h', 'j', 'k', 'l', ';' ; $20
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte $27, '`', 0, '#', 'z', 'x', 'c', 'v' ; $28
    .else
    .byte $27, '`', 0, $5C, 'z', 'x', 'c', 'v' ; $28
    .endif
    .byte 'b', 'n', 'm', ',', '.', '/', 0, 0 ; $30
    .byte 0, $20, 0, 0, 0, 0, 0, 0 ; $38
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $40
    .byte 0, 0, '-', 0, 0, 0, '+', 0 ; $48
    .byte 0, 0, 0, DELETE, 0, 0, 0, 0 ; $50
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $58
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte $5C, 0, 0, '(', ')', '/', '*', '7' ; $60
    .else
    .byte 0, 0, 0, '(', ')', '/', '*', '7' ; $60
    .endif
    .byte '8', '9', '4', '5', '6', '1', '2', '3' ; $68
    .byte '0', '.', RETURN, 0, 0, 0, 0, 0 ; $70
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $78

;; The characters with a shift key.
ShiftedKeys:
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte 0, ESCAPE, '!', '"', POUND_SIGN, '$', '%', '^' ; $00
    .else
    .byte 0, ESCAPE, '!', '@', '#', '$', '%', '^' ; $00
    .endif
    .byte '&', '*', '(', ')', '_', '+', BACKSPACE, $09 ; $08
    .byte 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I' ; $10
    .byte 'O', 'P', '{', '}', RETURN, 0, 'A', 'S' ; $18
    .byte 'D', 'F', 'G', 'H', 'J', 'K', 'L', ':' ; $20
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte '@', MACRON, 0, '~', 'Z', 'X', 'C', 'V' ; $28
    .else
    .byte '"', '~', 0, '|', 'Z', 'X', 'C', 'V' ; $28
    .endif
    .byte 'B', 'N', 'M', '<', '>', '?', 0, 0 ; $30
    .byte 0, $20, 0, 0, 0, 0, 0, 0 ; $38
    .byte 0, 0, 0, 0, 0, 0, 0, '7' ; $40
    .byte '8', 0, '-', '4', 0, '6', '+', 0 ; $48
    .byte '2', 0, '0', DELETE, 0, 0, 0, 0 ; $50
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $58
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte '|', 0, 0, '(', ')', '/', '*', '7' ; $60
    .else
    .byte 0, 0, 0, '(', ')', '/', '*', '7' ; $60
    .endif
    .byte '8', '9', '4', '5', '6', '1', '2', '3' ; $68
    .byte '0', '.', RETURN, 0, 0, 0, 0, 0 ; $70
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $78

;; The characters with Caps Lock.
CapsLockKeys:
    .byte 0, ESCAPE, '1', '2', '3', '4', '5', '6' ; $00
    .byte '7', '8', '9', '0', '-', '=', BACKSPACE, $09 ; $08
    .byte 'Q', 'W', 'E', 'R', 'T', 'Y', 'U', 'I' ; $10
    .byte 'O', 'P', '[', ']', RETURN, 0, 'A', 'S' ; $18
    .byte 'D', 'F', 'G', 'H', 'J', 'K', 'L', ';' ; $20
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte $27, '`', 0, '#', 'Z', 'X', 'C', 'V' ; $28
    .else
    .byte $27, '`', 0, $5C, 'Z', 'X', 'C', 'V' ; $28
    .endif
    .byte 'B', 'N', 'M', ',', '.', '/', 0, 0 ; $30
    .byte 0, $20, 0, 0, 0, 0, 0, 0 ; $38
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $40
    .byte 0, 0, '-', 0, 0, 0, '+', 0 ; $48
    .byte 0, 0, 0, DELETE, 0, 0, 0, 0 ; $50
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $58
    .if VERSION_COUNTRY = COUNTRY_BRITAIN
    .byte $5C, 0, 0, '(', ')', '/', '*', '7' ; $60
    .else
    .byte 0, 0, 0, '(', ')', '/', '*', '7' ; $60
    .endif
    .byte '8', '9', '4', '5', '6', '1', '2', '3' ; $68
    .byte '0', '.', RETURN, 0, 0, 0, 0, 0 ; $70
    .byte 0, 0, 0, 0, 0, 0, 0, 0 ; $78
