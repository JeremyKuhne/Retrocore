; retrocore: style=strict
;; DOS's console, for any machine that runs PC DOS or MS-DOS
;;
;; `environment.inc` names DOS's functions, and the characters that end a line.

.include <environment.inc>

;; The console the program writes to.
.scope Console

.section CODE

;; Readies the console. DOS's is ready when it starts the program.
.proc Start
    ret
.endproc

;; Writes a character.
;; In: AL = the character, in ASCII
;; Changes: AX, DL
.proc Write
    mov  dl,al
    mov  ah,DOS_WRITE_CHARACTER
    int  INT_DOS
    ret
.endproc

;; Ends the line: a Return and a line feed, which DOS takes as two characters.
;; Changes: AX, DL
.proc NewLine
    mov  al,RETURN
    call Write
    mov  al,LINE_FEED
    jmps Write
.endproc

.endscope
