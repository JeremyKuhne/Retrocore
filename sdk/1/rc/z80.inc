; retrocore: style=strict
;; The portable macros on the Z80: each calls a routine of <Rc>, which the machine's or the environment's file of
;; this folder gives
;;
;; <rc.inc> includes it on a Z80 target, once a build. It defines the macros and the line buffer's bookkeeping that
;; every target's <Rc::GetLine> shares, then includes the target's routines: CP/M's on every Z80 machine that runs it,
;; whose console is the system's, and otherwise the machine's. Under Level II, and under LDOS on the Model III, it
;; includes the TRS-80's `machine.inc`, whose ROM calls the routines make, before <Rc>, so its names stay global.

;; Writes a character.
;; In: A = the character, in ASCII; <RC_NEWLINE> ends the line
;; Keeps: A, BC, DE, HL, IX, IY
.macro rc_putchar
    CALL Rc::PutChar
.endmacro

;; Waits for a key, without showing it.
;; Out: A = its character, in ASCII; <RC_NEWLINE> for Return
;; Keeps: BC, DE, HL, IX, IY
.macro rc_getkey
    CALL Rc::GetKey
.endmacro

;; Reads a line the user edits on the screen and ends with Return, which the line leaves out. Characters past the
;; buffer's room are left out too.
;; Parameters: buffer = where the line goes, in ASCII, ending in a 0; size = the buffer's bytes, 1 to 256, the 0
;; included
;; Out: A = the line's characters, without the 0
;; Keeps: BC, DE, HL, IX, IY
.macro rc_getline buffer, size
    .assert (size) >= 1 && (size) <= 256, "rc_getline's size is 1 to 256 bytes, the 0 at the end included."
    PUSH HL
    LD HL,buffer
    LD [Rc::LineBuffer],HL
    POP HL
    LD A,<((size) - 1)
    LD [Rc::LineRoom],A
    CALL Rc::GetLine
.endmacro

;; Clears the screen, with the cursor at its top left; on a CP/M machine whose terminal's clear is not known, at its
;; bottom left, the old text scrolled off.
;; Keeps: BC, DE, HL, IX, IY
.macro rc_cls
    CALL Rc::Clear
.endmacro

;; Ends the program as its environment ends one. It never returns.
.macro rc_exit
    JP Rc::Exit
.endmacro

.if .defined(RC_ENV_LEVEL2)
.include <machine.inc>
.elseif .defined(RC_ENV_TRSDOS)
.if .not TRSDOS6
.include <machine.inc>
.endif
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

;; Ends the line in the line buffer with its 0.
;; In: A = the line's characters
;; Out: A = the line's characters
;; Keeps: BC, DE, IX, IY
.proc EndLine
    LD HL,[LineBuffer]
    PUSH AF
    ADD A,L
    LD L,A
    JR NC,Ended
    INC H

    Ended:
    LD [HL],0
    POP AF
    RET
.endproc

.if .defined(RC_ENV_CPM)
.include <rc/cpm.inc>
.elseif .defined(RC_MACHINE_TRS80) && (.defined(RC_ENV_LEVEL2) || .defined(RC_ENV_TRSDOS))
.include <rc/trs80.inc>
.else
.error "The SDK's portable macros are not yet built for this target's machine."
.endif

.endscope
