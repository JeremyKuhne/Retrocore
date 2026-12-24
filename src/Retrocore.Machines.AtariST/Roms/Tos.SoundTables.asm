; retrocore: style=strict
;; TOS: THE CONSOLE'S SOUNDS
;;
;; The sounds that <PlaySound> plays for the bell and for a key. Tos.asm describes the system as a whole.

;; The sound of the bell, as `Dosound` takes it.
BellSound:
    .byte 0, $34
    .byte 1, $00
    .byte 2, $00
    .byte 3, $00
    .byte 4, $00
    .byte 5, $00
    .byte 6, $00
    .byte MIXER, $FE
    .byte 8, $10
    .byte 9, $00
    .byte 10, $00
    .byte 11, $00
    .byte 12, $10
    .byte 13, $09
    .byte SOUND_WAIT, 0

;; The click of a key.
KeySound:
    .byte 0, $3B
    .byte 1, $00
    .byte 2, $00
    .byte 3, $00
    .byte 4, $00
    .byte 5, $00
    .byte 6, $00
    .if TOS_VERSION >= $200
    .byte 9, $00
    .byte 10, $00
    .endif
    .byte MIXER, $FE
    .byte 8, $10
    .byte 13, $03
    .byte 11, $80
    .byte 12, $01
    .byte SOUND_WAIT, 0
