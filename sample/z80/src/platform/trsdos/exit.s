; retrocore: style=strict
;; How a program ends under a TRS-80 DOS: back at the DOS's prompt
;;
;; The DOS loaded the program and started it on its own stack, so the program goes back to the DOS's command loop: on
;; the Model III by LDOS's exit, on the Model 4 by TRSDOS 6's exit SVC with no return code. The DOS names come from
;; <environment.inc>, which console.s includes: the build assembles a platform folder's files in the order of their
;; names, so console.s comes before this file.

.section CODE

;; Goes back to the DOS's prompt. It never returns.
.proc Exit
    .if .defined(RC_MODEL_TRS80_MODEL4)
    LD HL,0
    Svc EXIT_SVC
    .else
    JP DosExit
    .endif
.endproc
