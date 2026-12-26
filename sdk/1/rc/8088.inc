; retrocore: style=strict
;; The portable macros on the 8088: each calls a routine of <Rc>, which the machine's file of this folder gives
;;
;; <rc.inc> includes it on an 8088 target, once a build. It defines the macros, includes the machine's header, then
;; includes the machine's routines. The program's code, data and stack are in one segment, as its environment starts
;; it, so DS holds that segment where a macro runs.

;; Writes a character.
;; In: AL = the character, in ASCII; <RC_NEWLINE> ends the line
;; Keeps: AX, BX, CX, DX, SI, DI, BP, DS, ES
.macro rc_putchar
    call Rc::PutChar
.endmacro

;; Waits for a key, without showing it.
;; Out: AL = its character, in ASCII; <RC_NEWLINE> for Enter
;; Changes: AH
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.macro rc_getkey
    call Rc::GetKey
.endmacro

;; Reads a line the user edits on the screen and ends with Enter, which the line leaves out. Characters past the
;; buffer's room are left out too.
;; Parameters: buffer = where the line goes, in ASCII, ending in a 0; size = the buffer's bytes, 1 to 256, the 0
;; included
;; Out: AX = the line's characters, without the 0
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.macro rc_getline buffer, size
    .assert (size) >= 1 && (size) <= 256, "rc_getline's size is 1 to 256 bytes, the 0 at the end included."
    mov  WORD [Rc::LineBuffer],buffer
    mov  BYTE [Rc::LineRoom],(size) - 1
    call Rc::GetLine
.endmacro

;; Clears the screen, with the cursor at its top left.
;; Changes: AX
;; Keeps: BX, CX, DX, SI, DI, BP, DS, ES
.macro rc_cls
    call Rc::Clear
.endmacro

;; Ends the program as its environment ends one. It never comes back to the program.
.macro rc_exit
    jmp  Rc::Exit
.endmacro

.if .defined(RC_MACHINE_IBMPC) || .defined(RC_MACHINE_PCJR) || .defined(RC_MACHINE_TANDY1000)
.include <ascii.inc>
.include <machine.inc>
.endif

;; The routines the portable macros call.
.scope Rc

.section BSS

;; Where the line goes, a word, which <rc_getline> sets.
LineBuffer:
    .res 2

;; The characters the line buffer takes, its size less the 0 that ends it, which <rc_getline> sets.
LineRoom:
    .res 1

.section CODE

.if .defined(RC_MACHINE_IBMPC) || .defined(RC_MACHINE_PCJR) || .defined(RC_MACHINE_TANDY1000)
.include <rc/pc.inc>
.else
.error "The SDK's portable macros are not yet built for this target's machine."
.endif

.endscope
