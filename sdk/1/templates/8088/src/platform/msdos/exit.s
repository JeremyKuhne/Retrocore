; retrocore: style=strict
;; How a program ends under DOS: back at its prompt
;;
;; The DOS names come from `environment.inc`, which console.s includes: the build assembles a platform folder's files
;; in the order of their names, so console.s comes before this file.

.section CODE

;; Ends the program, with no error for a batch file. It never returns.
.proc Exit
    mov  al,0
    mov  ah,DOS_EXIT
    int  INT_DOS
.endproc
