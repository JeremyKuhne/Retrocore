; retrocore: style=strict
;; The second bank's macros.

;; A way from the first bank to a routine of this one: only the jump runs here.
;; Parameters:
;;   routine = the routine
.macro FromFirstBank routine
    sta RomBankToggle
    jmp routine
.endmacro
