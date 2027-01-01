; retrocore: style=strict
;; The dots of the first 128 characters in pictures, Retrocore's own drawings. Each has eight lines of eight dots, from
;; the top, with bit 7 at the left. Programs read them here, at F000:FA6E, where every PC has its own.

PictureCharacters:
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; blank
    .byte $7E, $81, $A5, $81, $A5, $99, $81, $7E ; face
    .byte $7E, $FF, $DB, $FF, $DB, $E7, $FF, $7E ; dark face
    .byte $6C, $FE, $FE, $FE, $7C, $38, $10, $00 ; heart
    .byte $10, $38, $7C, $FE, $7C, $38, $10, $00 ; diamond
    .byte $38, $38, $FE, $FE, $D6, $10, $38, $00 ; club
    .byte $10, $38, $7C, $FE, $FE, $28, $38, $00 ; spade
    .byte $00, $00, $18, $3C, $3C, $18, $00, $00 ; dot
    .byte $FF, $FF, $E7, $C3, $C3, $E7, $FF, $FF ; dot, dark
    .byte $00, $3C, $66, $42, $42, $66, $3C, $00 ; ring
    .byte $FF, $C3, $99, $BD, $BD, $99, $C3, $FF ; ring, dark
    .byte $07, $03, $0D, $78, $CC, $CC, $CC, $78 ; male
    .byte $3C, $66, $66, $66, $3C, $18, $7E, $18 ; female
    .byte $3F, $33, $3F, $30, $30, $70, $F0, $E0 ; note
    .byte $7F, $63, $7F, $63, $63, $67, $E6, $C0 ; two notes
    .byte $18, $DB, $3C, $E7, $E7, $3C, $DB, $18 ; sun
    .byte $80, $E0, $F8, $FE, $F8, $E0, $80, $00 ; right mark
    .byte $02, $0E, $3E, $FE, $3E, $0E, $02, $00 ; left mark
    .byte $18, $3C, $7E, $18, $18, $7E, $3C, $18 ; up and down arrow
    .byte $66, $66, $66, $66, $66, $00, $66, $00 ; two exclamation marks
    .byte $7F, $DB, $DB, $7B, $1B, $1B, $1B, $00 ; paragraph
    .byte $3E, $60, $3C, $66, $3C, $0C, $78, $00 ; section
    .byte $00, $00, $00, $00, $7E, $7E, $7E, $00 ; bar
    .byte $18, $3C, $7E, $18, $7E, $3C, $18, $FF ; up and down arrow on a line
    .byte $18, $3C, $7E, $18, $18, $18, $18, $00 ; up arrow
    .byte $18, $18, $18, $18, $7E, $3C, $18, $00 ; down arrow
    .byte $00, $18, $0C, $FE, $0C, $18, $00, $00 ; right arrow
    .byte $00, $30, $60, $FE, $60, $30, $00, $00 ; left arrow
    .byte $00, $00, $C0, $C0, $C0, $FE, $00, $00 ; corner
    .byte $00, $24, $66, $FF, $66, $24, $00, $00 ; left and right arrow
    .byte $18, $3C, $3C, $7E, $7E, $FF, $FF, $00 ; up mark
    .byte $FF, $FF, $7E, $7E, $3C, $3C, $18, $00 ; down mark
    .byte $00, $00, $00, $00, $00, $00, $00, $00 ; space
    .byte $30, $30, $30, $30, $30, $00, $30, $00 ; !
    .byte $D8, $D8, $D8, $00, $00, $00, $00, $00 ; "
    .byte $6C, $6C, $FE, $6C, $FE, $6C, $6C, $00 ; #
    .byte $30, $7C, $C0, $78, $0C, $F8, $30, $00 ; $
    .byte $C6, $CC, $18, $30, $60, $CC, $8C, $00 ; %
    .byte $38, $6C, $38, $76, $DC, $CC, $76, $00 ; &
    .byte $30, $30, $60, $00, $00, $00, $00, $00 ; '
    .byte $18, $30, $60, $60, $60, $30, $18, $00 ; (
    .byte $60, $30, $18, $18, $18, $30, $60, $00 ; )
    .byte $00, $CC, $78, $FC, $78, $CC, $00, $00 ; *
    .byte $00, $30, $30, $FC, $30, $30, $00, $00 ; +
    .byte $00, $00, $00, $00, $00, $30, $30, $60 ; ,
    .byte $00, $00, $00, $FC, $00, $00, $00, $00 ; -
    .byte $00, $00, $00, $00, $00, $30, $30, $00 ; .
    .byte $0C, $0C, $18, $30, $60, $C0, $C0, $00 ; /
    .byte $78, $CC, $DC, $FC, $EC, $CC, $78, $00 ; 0
    .byte $30, $70, $30, $30, $30, $30, $78, $00 ; 1
    .byte $78, $CC, $0C, $38, $60, $C0, $FC, $00 ; 2
    .byte $78, $CC, $0C, $38, $0C, $CC, $78, $00 ; 3
    .byte $18, $38, $78, $D8, $FC, $18, $18, $00 ; 4
    .byte $FC, $C0, $F8, $0C, $0C, $CC, $78, $00 ; 5
    .byte $38, $60, $C0, $F8, $CC, $CC, $78, $00 ; 6
    .byte $FC, $0C, $18, $30, $30, $30, $30, $00 ; 7
    .byte $78, $CC, $CC, $78, $CC, $CC, $78, $00 ; 8
    .byte $78, $CC, $CC, $7C, $0C, $18, $70, $00 ; 9
    .byte $00, $30, $30, $00, $00, $30, $30, $00 ; :
    .byte $00, $30, $30, $00, $00, $30, $30, $60 ; ;
    .byte $18, $30, $60, $C0, $60, $30, $18, $00 ; <
    .byte $00, $00, $FC, $00, $00, $FC, $00, $00 ; =
    .byte $60, $30, $18, $0C, $18, $30, $60, $00 ; >
    .byte $78, $CC, $0C, $18, $30, $00, $30, $00 ; ?
    .byte $7C, $C6, $DE, $DE, $DE, $C0, $7C, $00 ; @
    .byte $78, $CC, $CC, $FC, $CC, $CC, $CC, $00 ; A
    .byte $F8, $CC, $CC, $F8, $CC, $CC, $F8, $00 ; B
    .byte $78, $CC, $C0, $C0, $C0, $CC, $78, $00 ; C
    .byte $F0, $D8, $CC, $CC, $CC, $D8, $F0, $00 ; D
    .byte $FC, $C0, $C0, $F8, $C0, $C0, $FC, $00 ; E
    .byte $FC, $C0, $C0, $F8, $C0, $C0, $C0, $00 ; F
    .byte $78, $CC, $C0, $FC, $CC, $CC, $7C, $00 ; G
    .byte $CC, $CC, $CC, $FC, $CC, $CC, $CC, $00 ; H
    .byte $78, $30, $30, $30, $30, $30, $78, $00 ; I
    .byte $1C, $0C, $0C, $0C, $CC, $CC, $78, $00 ; J
    .byte $CC, $D8, $F0, $E0, $F0, $D8, $CC, $00 ; K
    .byte $C0, $C0, $C0, $C0, $C0, $C0, $FC, $00 ; L
    .byte $C6, $EE, $FE, $D6, $C6, $C6, $C6, $00 ; M
    .byte $C6, $E6, $F6, $DE, $CE, $C6, $C6, $00 ; N
    .byte $78, $CC, $CC, $CC, $CC, $CC, $78, $00 ; O
    .byte $F8, $CC, $CC, $F8, $C0, $C0, $C0, $00 ; P
    .byte $78, $CC, $CC, $CC, $DC, $D8, $76, $00 ; Q
    .byte $F8, $CC, $CC, $F8, $F0, $D8, $CC, $00 ; R
    .byte $7C, $C0, $C0, $78, $0C, $0C, $F8, $00 ; S
    .byte $FC, $30, $30, $30, $30, $30, $30, $00 ; T
    .byte $CC, $CC, $CC, $CC, $CC, $CC, $78, $00 ; U
    .byte $CC, $CC, $CC, $CC, $CC, $78, $30, $00 ; V
    .byte $C6, $C6, $C6, $D6, $FE, $EE, $C6, $00 ; W
    .byte $C6, $6C, $38, $38, $38, $6C, $C6, $00 ; X
    .byte $CC, $CC, $CC, $78, $30, $30, $30, $00 ; Y
    .byte $FC, $0C, $18, $30, $60, $C0, $FC, $00 ; Z
    .byte $78, $60, $60, $60, $60, $60, $78, $00 ; [
    .byte $C0, $C0, $60, $30, $18, $0C, $0C, $00 ; \
    .byte $78, $18, $18, $18, $18, $18, $78, $00 ; ]
    .byte $30, $78, $CC, $00, $00, $00, $00, $00 ; ^
    .byte $00, $00, $00, $00, $00, $00, $00, $FF ; _
    .byte $60, $30, $18, $00, $00, $00, $00, $00 ; `
    .byte $00, $00, $78, $0C, $7C, $CC, $7C, $00 ; a
    .byte $C0, $C0, $F8, $CC, $CC, $CC, $F8, $00 ; b
    .byte $00, $00, $78, $CC, $C0, $CC, $78, $00 ; c
    .byte $0C, $0C, $7C, $CC, $CC, $CC, $7C, $00 ; d
    .byte $00, $00, $78, $CC, $FC, $C0, $78, $00 ; e
    .byte $38, $60, $60, $F0, $60, $60, $60, $00 ; f
    .byte $00, $00, $7C, $CC, $CC, $7C, $0C, $78 ; g
    .byte $C0, $C0, $F8, $CC, $CC, $CC, $CC, $00 ; h
    .byte $30, $00, $70, $30, $30, $30, $78, $00 ; i
    .byte $18, $00, $38, $18, $18, $18, $D8, $70 ; j
    .byte $C0, $C0, $D8, $F0, $E0, $F0, $D8, $00 ; k
    .byte $70, $30, $30, $30, $30, $30, $78, $00 ; l
    .byte $00, $00, $EC, $FE, $D6, $D6, $D6, $00 ; m
    .byte $00, $00, $F8, $CC, $CC, $CC, $CC, $00 ; n
    .byte $00, $00, $78, $CC, $CC, $CC, $78, $00 ; o
    .byte $00, $00, $F8, $CC, $CC, $F8, $C0, $C0 ; p
    .byte $00, $00, $7C, $CC, $CC, $7C, $0C, $0C ; q
    .byte $00, $00, $F8, $EC, $C0, $C0, $C0, $00 ; r
    .byte $00, $00, $7C, $C0, $78, $0C, $F8, $00 ; s
    .byte $60, $60, $F0, $60, $60, $6C, $38, $00 ; t
    .byte $00, $00, $CC, $CC, $CC, $CC, $7C, $00 ; u
    .byte $00, $00, $CC, $CC, $CC, $78, $30, $00 ; v
    .byte $00, $00, $C6, $D6, $D6, $FE, $6C, $00 ; w
    .byte $00, $00, $C6, $6C, $38, $6C, $C6, $00 ; x
    .byte $00, $00, $CC, $CC, $CC, $7C, $0C, $78 ; y
    .byte $00, $00, $FC, $18, $30, $60, $FC, $00 ; z
    .byte $1C, $30, $30, $60, $30, $30, $1C, $00 ; {
    .byte $30, $30, $30, $00, $30, $30, $30, $00 ; |
    .byte $E0, $30, $30, $18, $30, $30, $E0, $00 ; }
    .byte $00, $6C, $F8, $00, $00, $00, $00, $00 ; ~
    .byte $00, $10, $38, $6C, $C6, $C6, $FE, $00 ; house
.assert * - PictureCharacters = 1024, "128 characters of 8 bytes."
