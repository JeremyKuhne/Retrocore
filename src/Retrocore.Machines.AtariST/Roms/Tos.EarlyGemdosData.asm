; retrocore: style=strict
;; TOS 1.00 AND 1.02: GEMDOS'S DATA
;;
;; What GEMDOS starts with. Tos.GemdosTables.asm has its calls.

;; The address <GemdosStackEnd>, a long.
GemdosStack:
    Long GemdosStackEnd

;; For each number of bits from 0 to 15, a word with so many low bits set.
BitMasks:
    .dbyt 0, $0001, $0003, $0007, $000F, $001F, $003F, $007F
    .dbyt $00FF, $01FF, $03FF, $07FF, $0FFF, $1FFF, $3FFF, $7FFF

;; The long -1, for <FindEntry>.
FromSearched:
    Long $FFFFFFFF

;; The start of a directory's entry for itself, up to the time: the name, and 0 for the rest.
DotEntry:
    .byte ".          "
    .res 11, 0

;; The start of its entry for the directory that it is in, in the same way.
DotDotEntry:
    .byte "..         "
    .res 11, 0

;; The keys that <EditLine> has a routine for: nine longs, the last 0.
LineKeys:
    Long $03 ; Control with C
    Long BACKSPACE
    Long LINE_FEED
    Long RETURN
    Long $12 ; Control with R
    Long $15 ; Control with U
    Long $18 ; Control with X
    Long DELETE
    Long 0

;; The addresses of the routines, the last for all other keys.
LineKeyRoutines:
    Long EditLine::Break
    Long EditLine::RemoveOne
    Long EditLine::EndLine
    Long EditLine::EndLine
    Long EditLine::ShowAgain
    Long EditLine::StartAgain
    Long EditLine::RemoveAll
    Long EditLine::RemoveOne
    Long EditLine::AddCharacter
