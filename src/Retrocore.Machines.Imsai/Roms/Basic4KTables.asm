; retrocore: style=strict
;; 4K BASIC's words and constants, for Basic4K.asm.

;; Ends a statement's word with a 0 and the address of its routine.
;; Parameters:
;;   routine = the routine
.macro Runs routine
    .byte 0
    .word routine
.endmacro

;; The words, as far as they are looked at. Each ends with a 0.
.scope Words

;; LIST.
;; Also: LISTL (IMSB4K)
List:
    .asciiz "LIS"

;; NEW.
;; Also: NEWLI (IMSB4K)
New:
    .asciiz "NEW"

;; RUN.
;; Also: RUNLI (IMSB4K)
Run:
    .asciiz "RUN"

;; RND.
;; Also: RNDLI (IMSB4K)
Rnd:
    .asciiz "RND"

;; ABS.
;; Also: ABSLI (IMSB4K)
Abs:
    .asciiz "ABS"

;; SQR.
;; Also: SQRLI (IMSB4K)
Sqr:
    .asciiz "SQR"

;; SGN.
;; Also: SGNLI (IMSB4K)
Sgn:
    .asciiz "SGN"

;; The statements. The address of its routine follows each one's 0, and another 0 ends them.
;; Also: JMPTB (IMSB4K), IFLIT (IMSB4K)
Statements:
    .byte "IF"
    Runs ::Statements::If

;; READ.
;; Also: READL (IMSB4K)
Read:
    .byte "READ"
    Runs ::Statements::Read

;; DATA, which does nothing when it is run.
;; Also: DATAL (IMSB4K)
Data:
    .byte "DATA"
    Runs Commands::RunNext

;; FOR.
;; Also: FORLI (IMSB4K)
For:
    .byte "FOR"
    Runs ::Statements::For

;; NEXT.
;; Also: NEXTL (IMSB4K)
Next:
    .byte "NEXT"
    Runs ::Statements::Next

;; GOSUB.
;; Also: GOSUX (IMSB4K)
Gosub:
    .byte "GOSUB"
    Runs ::Statements::Gosub

;; RETURN.
;; Also: RETLI (IMSB4K)
Return:
    .byte "RET"
    Runs ::Statements::Return

;; INPUT.
;; Also: INPUX (IMSB4K)
Input:
    .byte "INPUT"
    Runs ::Statements::Input

;; PRINT, whose end is <Int>.
;; Also: PRINX (IMSB4K)
Print:
    .byte "PR"

;; INT.
;; Also: INTLI (IMSB4K)
Int:
    .byte "INT"
    Runs ::Statements::Print
    .byte "?"
    Runs ::Statements::Print

;; GOTO, whose end is <To>.
;; Also: GOTOL (IMSB4K)
Goto:
    .byte "GO"

;; TO.
;; Also: TOLIT (IMSB4K)
To:
    .byte "TO"
    Runs ::Statements::Goto

;; LET.
;; Also: LETLI (IMSB4K)
Let:
    .byte "LET"
    Runs ::Statements::Let

;; STOP, which goes back for a command.
;; Also: STOPL (IMSB4K)
Stop:
    .byte "STO"
    Runs Commands::ReadCommand

;; END, which does nothing: the program goes on.
;; Also: ENDLI (IMSB4K)
End:
    .byte "END"
    Runs Commands::RunNext

;; REM, which does nothing.
;; Also: REMLI (IMSB4K)
Rem:
    .byte "REM"
    Runs Commands::RunNext
    .byte 0

;; `STEP`.
;; Also: STEPL (IMSB4K)
Step:
    .asciiz "STEP"

;; THEN.
;; Also: THENL (IMSB4K)
Then:
    .asciiz "THEN"

.endscope

;; What is shown between an error's letters and the line's number.
;; Also: ERRXR (IMSB4K)
ErrorText:
    .byte " ERR @ ", END_OPEN

;; The whole numbers that the functions work with.
.scope Constants

;; 1.
;; Also: ONE (IMSB4K)
One:
    .byte 0, $10, $00, $00

;; 2.
;; Also: TWO (IMSB4K)
Two:
    .byte 0, $20, $00, $00

;; 3.
;; Also: THREE (IMSB4K)
Three:
    .byte 0, $30, $00, $00

.endscope

;; What <Functions::Random> multiplies by, .837419.
;; Also: RNDX (IMSB4K)
RandomFactor:
    .byte <-1 & EXPONENT_MASK, $83, $74, $19
