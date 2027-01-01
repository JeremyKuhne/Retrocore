; retrocore: style=strict
;; The BIOS's console, on a bare IBM PC, PC XT, PC AT, PCjr or Tandy 1000
;;
;; The BIOS has started before a bare program does, so its services write on the screen. `machine.inc` names them.

.include <machine.inc>

;; The console the program writes to.
.scope Console

.section CODE

;; Readies the console: a clear screen, with the cursor at its top.
;; Changes: AX, BP
.proc Start
    mov  al,MODE_COLOR_80
    mov  ah,VIDEO_SET_MODE
    int  INT_VIDEO
    ret
.endproc

;; Writes a character at the cursor, which moves on, and scrolls the screen at its end.
;; In: AL = the character, in ASCII
;; Changes: AX, BX, BP
.proc Write
    xor  bx,bx
    mov  ah,VIDEO_TELETYPE
    int  INT_VIDEO
    ret
.endproc

;; Ends the line: a Return and a line feed, which the BIOS takes as two characters.
;; Changes: AX, BX, BP
.proc NewLine
    mov  al,$0D
    call Write
    mov  al,$0A
    jmps Write
.endproc

.endscope
