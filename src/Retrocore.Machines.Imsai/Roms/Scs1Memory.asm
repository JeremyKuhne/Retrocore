; retrocore: style=strict
;; The Self-Contained System's table of commands and the ones that show and move memory, for Scs1.asm.

; The second part of the commands.
.scope Commands continued

;; One entry of <Commands::Table>: a command and its routine.
;; Parameters:
;;   name = the command, four letters
;;   routine = the routine
.macro Command name, routine
    .byte name
    .word routine
.endmacro

;; The commands. A line's first four letters give the command, whatever follows them up to a space.
;; Also: CTAB (SCS76)
Table:
    Command "DUMP", Dump
    Command "EXEC", Execute
    Command "ENTR", Enter
    Command "FILE", Files::Choose
    Command "LIST", Editor::List
    Command "DELT", Editor::Delete
    Command "ASSM", Assembler::Assemble
    Command "PAGE", MovePage
    Command "CUST", UserCommand
    Command "BREK", BreakPointCommands::Set
    Command "PROC", BreakPointCommands::Proceed

;; The commands in <Table>.
;; Also: NCOM (SCS76)
COMMAND_COUNT = (* - Table) / (NUMBER_LENGTH + 2)

;; Where the user's own command is. Its return comes back to <Monitor>.
UserCommand = $2000

;; Says WHAT unless the command had a parameter.
;; Keeps: B, C, D, E, H, L
;; Also: VCHK (SCS76)
.proc NeedFirst
    lda FirstText
    ora a
    jz Failed
    ret
.endproc

;; Shows memory from the first parameter to the second, or the first's byte alone. A new line starts at each address
;; that ends in 0.
;; Also: DUMP (SCS76)
.proc Dump
    call NeedFirst

    ;; Starts a line.
    ;; Also: DUMS (SCS76)
    NextRow:
    call Console::NewLine

    ;; Shows a byte.
    ;; Also: DUM1 (SCS76)
    NextByte:
    lhld FirstValue
    mov a,m
    call Numbers::ShowByteAndSpace
    call Numbers::NextAddress
    rc
    mov a,l
    ani $0F
    jnz NextByte
    jmp NextRow
.endproc

;; Copies 256 bytes from the first parameter to the second.
;; Also: PAGE (SCS76)
.proc MovePage
    call NeedFirst
    lda SecondText
    ora a
    jz Failed
    lhld FirstValue
    xchg
    lhld SecondValue
    mvi b,PAGE_LENGTH

    ;; Copies a byte.
    ;; Also: PAG1 (SCS76)
    NextByte:
    ldax d
    mov m,a
    inx h
    inx d
    dcr b
    jnz NextByte
    ret
.endproc

.endscope
