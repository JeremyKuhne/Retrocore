; retrocore: style=strict
;; The portable macros on the TMS 9900: each calls a routine of <Rc>, which the machine's file of this folder gives
;;
;; <rc.inc> includes it on a TMS 9900 target, once a build. It defines the macros, includes the machine's header, then
;; includes the machine's routines. Each routine has a workspace of its own, which `BLWP` switches to, so it keeps
;; every register of the program's, R11 too, but the R0 a result goes in, and the status.

;; Writes a character.
;; In: R0 = the character, in ASCII, in its high byte; <RC_NEWLINE> ends the line
;; Keeps: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15
.macro rc_putchar
    blwp @Rc::PutChar
.endmacro

;; Waits for a key, without showing it.
;; Out: R0 = its character, in ASCII, in the high byte; <RC_NEWLINE> for ENTER. The low byte stays.
;; Keeps: R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15
.macro rc_getkey
    blwp @Rc::GetKey
.endmacro

;; Reads a line the user edits on the screen and ends with ENTER, which the line leaves out. Characters past the
;; buffer's room are left out too.
;; Parameters: buffer = where the line goes, in ASCII, ending in a 0; size = the buffer's bytes, 1 to 256, the 0
;; included
;; Out: R0 = the line's characters, without the 0, as a word
;; Keeps: R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15
.macro rc_getline buffer, size
    .assert (size) >= 1 && (size) <= 256, "rc_getline's size is 1 to 256 bytes, the 0 at the end included."
    blwp @Rc::GetLine
    .dbyt buffer, (size) - 1
.endmacro

;; Clears the screen, with the cursor at its top left.
;; Keeps: R0, R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15
.macro rc_cls
    blwp @Rc::Clear
.endmacro

;; Ends the program as its environment ends one. It never comes back to the program.
.macro rc_exit
    b    @Rc::Exit
.endmacro

.if .defined(RC_MACHINE_TI99)
.include <machine.inc>
.endif

;; The routines the portable macros call.
.scope Rc

.if .defined(RC_MACHINE_TI99)
.include <rc/ti99.inc>
.else
.error "The SDK's portable macros are not yet built for this target's machine."
.endif

.endscope
