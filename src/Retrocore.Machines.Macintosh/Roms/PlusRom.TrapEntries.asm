; retrocore: style=strict
;; Macintosh Plus and SE ROMs: the entries of the traps' table
;;
;; The macros that make <PackedTraps>, which each of the ROMs has its own of.

;; An entry of <PackedTraps>: a byte, for a routine 2 to 252 bytes after the last one.
;; Parameters:
;;   last = the last routine
;;   routine = the trap's routine
.macro NearRoutine last, routine
    .byte $80 | (routine - last) / 2
.endmacro

;; An entry of <PackedTraps>: a word, for a routine 254 to 32,766 bytes after the last one, or up to 32,768 before it.
;; Parameters:
;;   last = the last routine
;;   routine = the trap's routine
.macro NextRoutine last, routine
    .dbyt ((routine - last) >> 1) & $7FFF
.endmacro

;; An entry of <PackedTraps>: a byte of $FF and a long, for a routine farther away.
;; Parameters:
;;   routine = the trap's routine
.macro FarRoutine routine
    .byte $FF
    .dbyt (routine - RomStart) >> 16, (routine - RomStart) & $FFFF
.endmacro

;; Entries of <PackedTraps>: bytes, for traps that have no routine.
;; Parameters:
;;   count = how many traps
.macro NoRoutine count
    .repeat count
        .byte $80
    .endrepeat
.endmacro
