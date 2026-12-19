; retrocore: style=strict
;; The portable macros on the 6502: each calls a routine of <Rc>, which the machine's file of this folder gives
;;
;; <rc.inc> includes it on a 6502 target, once a build. It defines the macros, the line buffer's bookkeeping that every
;; machine's <Rc::GetLine> shares, then includes the target's machine's routines.

;; Writes a character.
;; In: A = the character, in ASCII; <RC_NEWLINE> ends the line
;; Keeps: A, X, Y
.macro rc_putchar
    jsr Rc::PutChar
.endmacro

;; Waits for a key, without showing it.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for Return
;; Keeps: X, Y
.macro rc_getkey
    jsr Rc::GetKey
.endmacro

;; Reads a line the user edits on the screen and ends with Return, which the line leaves out. Characters past the
;; buffer's room are left out too.
;; Parameters: buffer = where the line goes, in ASCII, ending in a 0; size = the buffer's bytes, 1 to 256, the 0
;; included
;; Out: A = the line's characters, without the 0
;; Keeps: X, Y
.macro rc_getline buffer, size
    .assert (size) >= 1 && (size) <= 256, "rc_getline's size is 1 to 256 bytes, the 0 at the end included."
    lda #<(buffer)
    sta Rc::LineStore::Store + 1
    lda #>(buffer)
    sta Rc::LineStore::Store + 2
    lda #<((size) - 1)
    sta Rc::LineRoom
    jsr Rc::GetLine
.endmacro

;; Clears the screen, with the cursor at its top left; on the Apple-1, which cannot clear its display, at its bottom
;; left, the old text scrolled off.
;; Keeps: X, Y
.macro rc_cls
    jsr Rc::Clear
.endmacro

;; Ends the program as its environment ends one. It never returns. Where the environment calls the program as a
;; subroutine, as BASIC's `SYS` and DFS's `*RUN` do, it returns from that call, so the stack must be as the program's
;; entry found it.
.macro rc_exit
    jmp Rc::Exit
.endmacro

.include <machine.inc>

;; The routines the portable macros call.
.scope Rc

.section BSS

;; X while a routine runs.
SavedX:
    .res 1

;; Y while a routine runs.
SavedY:
    .res 1

;; The characters the line buffer takes, its size less the 0 that ends it, which <rc_getline> sets.
LineRoom:
    .res 1

;; The characters the line buffer holds: those <Keep> has put there, or on the BBC Micro those the MOS read.
LineCount:
    .res 1

.section CODE

;; Empties the line buffer.
.proc StartLine
    lda #0
    sta LineCount
    rts
.endproc

;; Puts a character at the end of the line buffer, while it has room.
;; In: A = the character, in ASCII
.proc Keep
    ldx LineCount
    cpx LineRoom
    bcs Full
    jsr LineStore
    inc LineCount

    Full:
    rts
.endproc

;; Ends the line buffer with its 0.
;; Out: A = the line's characters, without the 0
.proc EndLine
    lda #0
    ldx LineCount
    jsr LineStore
    lda LineCount
    rts
.endproc

;; Stores a character in the line buffer, whose address <rc_getline> writes into the instruction here.
;; In: A = the character; X = where in the buffer
;; Keeps: A, X, Y
.proc LineStore
    Store:
    sta $FFFF,x
    rts
.endproc

.if .defined(RC_MACHINE_APPLE2)
.include <rc/apple2.inc>
.elseif .defined(RC_MACHINE_APPLE1)
.include <rc/apple1.inc>
.elseif .defined(RC_MACHINE_PET) || .defined(RC_MACHINE_C64) || .defined(RC_MACHINE_VIC20)
.include <rc/commodore.inc>
.elseif .defined(RC_MACHINE_APPLE3) && .defined(RC_ENV_SOS)
.include <rc/apple3.inc>
.elseif .defined(RC_MACHINE_BBC)
.include <rc/bbc.inc>
.else
.error "The SDK's portable macros are not yet built for this target's machine."
.endif

.endscope
