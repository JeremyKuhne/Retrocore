; retrocore: style=strict
;; The Commodore 64's console: the kernal's screen output
;;
;; The 64 starts in its character set of capitals and graphics, where ASCII's capitals are PETSCII's, so its targets
;; leave `LOWERCASE` 0 and the console writes ASCII as it is.

.include <machine.inc>

;; The console the program writes to.
.scope Console

.section CODE

;; Readies the console. The screen editor is ready once BASIC has started.
.proc Start
    rts
.endproc

;; Writes a character on the screen, with the kernal's CHROUT, which keeps X and Y.
;; In: A = the character, in ASCII: capitals alone, as `LOWERCASE` is 0
;; Keeps: X, Y
.proc Write
    jmp KernalCharacterOut
.endproc

;; Ends the line.
;; Keeps: X, Y
.proc NewLine
    lda #RETURN
    jmp Write
.endproc

.endscope
