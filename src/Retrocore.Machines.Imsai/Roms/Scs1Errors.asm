; retrocore: style=strict
;; The errors of the Self-Contained System's assembler, for Scs1.asm.

;; The errors. Each puts its letter at the start of <ListedLine>, and a later one on the same line replaces it.
.scope Errors

;; Marks a wrong register, whose value is then 0.
;; Out: HL = 0, A = the letter
;; Keeps: B, C, D, E
;; Also: ERRR (SCS76)
.proc WrongRegister
    mvi a,'R'

    ;; Marks another error.
    ;; In: A = the letter
    Mark:
    lxi h,0
    sta ListedLine
    ret
.endproc

;; Marks an operand that is put together wrongly, whose value is then 0.
;; Out: HL = 0, A = 0, zero = set, DE = <Opcode>'s address
;; Keeps: B, C
;; Also: ERRS (SCS76)
.proc Syntax
    mvi a,'S'

    ;; Marks another error of an operand.
    ;; In: A = the letter
    Mark:
    sta ListedLine
    lxi h,0
    jmp Operands::End::Return
.endproc

;; Marks a label that isn't defined, as <Syntax>.
;; Also: ERRU (SCS76)
.proc UndefinedLabel
    mvi a,'U'
    jmp Syntax::Mark
.endproc

;; Marks a value that doesn't fit in a byte, as <WrongRegister>.
;; Also: ERRV (SCS76)
.proc WrongValue
    mvi a,'V'
    jmp WrongRegister::Mark
.endproc

;; Shows an EQU without a label, in the first pass.
;; Also: ERRM (SCS76)
.proc MissingLabel
    mvi a,'M'
    sta ListedLine
    call Assembler::ShowLine::Always
    ret
.endproc

;; Marks a term that is not one, as <Syntax>.
;; Also: ERAR (SCS76)
.proc Argument
    mvi a,'A'
    jmp Syntax::Mark
.endproc

;; Marks an operation that isn't one, and in the second pass assembles three zeros for it.
;; Also: ERRO (SCS76)
.proc WrongOperation
    mvi a,'O'

    ;; Marks another error.
    ;; In: A = the letter
    Mark:
    sta ListedLine
    lda Pass
    ora a
    rz
    mvi c,3

    ;; Assembles a zero.
    ;; Also: ERO1 (SCS76)
    NextByte:
    xra a
    call Instructions::StoreByte
    dcr c
    jnz NextByte
    ret
.endproc

;; Marks a wrong label in the second pass, and assembles three zeros for its line.
;;
;; The second pass doesn't move <Location> past them, though the first did. So the lines after it are listed at
;; addresses three too low, and $ is three too low in them, up to the next ORG. The bytes go to the right places, which
;; <ObjectAddress> keeps, only up to there: ORG moves that by the difference to <Location>, which is three too many.
;; Also: ERRL (SCS76)
.proc WrongLabel
    mvi a,'L'
    jmp WrongOperation::Mark
.endproc

;; Shows a label that is defined again, in the first pass, and keeps its first value. But if the line is an EQU, that
;; still sets the value of the label that was added last, whichever it is.
;; Also: ERRD (SCS76)
.proc DuplicateLabel
    mvi a,'D'
    sta ListedLine
    call Assembler::ShowLine
    jmp Assembler::AssembleOperation
.endproc

.endscope
