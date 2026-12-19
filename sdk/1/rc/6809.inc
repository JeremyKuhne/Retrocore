; retrocore: style=strict
;; The portable macros on the 6809: each calls a routine of <Rc>, which the machine's file of this folder gives
;;
;; <rc.inc> includes it on a 6809 target, once a build. It defines the macros, includes the machine's header, then
;; defines the line buffer's bookkeeping and includes the machine's routines.

;; Writes a character.
;; In: A = the character, in ASCII; <RC_NEWLINE> ends the line
;; Keeps: A, B, X, Y, U
.macro rc_putchar
    jsr Rc::PutChar
.endmacro

;; Waits for a key, without showing it.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for ENTER
;; Keeps: B, X, Y, U
.macro rc_getkey
    jsr Rc::GetKey
.endmacro

;; Reads a line the user edits on the screen and ends with ENTER, which the line leaves out. Characters past the
;; buffer's room are left out too.
;; Parameters: buffer = where the line goes, in ASCII, ending in a 0; size = the buffer's bytes, 1 to 256, the 0
;; included
;; Out: A = the line's characters, without the 0
;; Keeps: B, X, Y, U
.macro rc_getline buffer, size
    .assert (size) >= 1 && (size) <= 256, "rc_getline's size is 1 to 256 bytes, the 0 at the end included."
    pshs x
    ldx #buffer
    stx Rc::LineBuffer
    puls x
    lda #<((size) - 1)
    sta Rc::LineRoom
    jsr Rc::GetLine
.endmacro

;; Clears the screen, with the cursor at its top left.
;; Keeps: B, X, Y, U
.macro rc_cls
    jsr Rc::Clear
.endmacro

;; Ends the program as its environment ends one. It never comes back to the program. Where the environment calls the
;; program as a subroutine, as Color BASIC's `EXEC` does, it returns from that call, so the stack must be as the
;; program's entry found it.
.macro rc_exit
    jmp Rc::Exit
.endmacro

.if .defined(RC_MACHINE_COCO)
.include <machine.inc>
.endif

;; The routines the portable macros call.
.scope Rc

.section BSS

;; Where the line goes, which <rc_getline> sets.
LineBuffer:
    .res 2

;; The characters the line buffer takes, its size less the 0 that ends it, which <rc_getline> sets.
LineRoom:
    .res 1

.section CODE

.if .defined(RC_MACHINE_COCO)
.include <rc/coco.inc>
.else
.error "The SDK's portable macros are not yet built for this target's machine."
.endif

.endscope
